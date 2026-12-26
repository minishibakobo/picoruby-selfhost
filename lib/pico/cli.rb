require "etc"

module Pico
  class CLI
    USAGE = <<~TEXT
      使い方:
        pico new NAME               project を作る
        pico run FILE [ARGS]        動かす (rp2040 / esp32 は FILE [SECONDS])
        pico test [FILTER] [-j N]   テストを並列に回す
                                    run と test は --vm wasm / --vm esp32 でほかの VM を使う (run は FILE の前に書く)
        pico rake [ARGS]            Rakefile の task を picorake で回す
        pico console                picoirb を開く
        pico build                  build_config/host.rb や Gemfile を足した時に build する
        pico lock [PLUGIN]          pico.lock を書き直す。PLUGIN を付けると、その plugin を最新にする
        pico flash                  板に焼く (rp2040 / esp32)
    TEXT
    LIB = File.expand_path(__dir__)

    def initialize(shell: Shell.new, dir: Dir.pwd, env: ENV, platform: RUBY_PLATFORM)
      @shell = shell
      @dir = dir
      @env = env
      @platform = platform
    end

    def run(argv)
      command, *args = argv
      usage_error if %w[build console flash].include?(command) && !args.empty?
      case command
      when "new" then create(args)
      when "run" then run_file(args)
      when "test" then test(args)
      when "rake" then rake(args)
      when "console" then host? ? console : target.console
      when "build" then host? ? build : target.build
      when "lock" then lock(args)
      when "flash" then host? ? raise(Error, "target host には焼く相手がありません") : target.flash
      when "help", "--help", "-h" then help
      else plugin(command, args)
      end
      0
    rescue Error => e
      $stdout.flush
      $stderr.puts "pico: #{e.message}"
      e.status
    end

    private

    def usage_error = raise(Error.new(USAGE, 2))
    def project = @project ||= Project.find(@dir)
    def host? = project.target == "host"
    def target = Targets.for(project, @shell, env: @env, platform: @platform)
    def host_build = HostBuild.new(project, @shell)

    def create(args)
      usage_error unless args.size == 1
      name = args.first
      Scaffold.new(name, @dir).create.each { |file| puts "  #{name}/#{file}" }
      puts "\n次にすること:\n  cd #{name}\n  pico run main.rb\n  pico test"
    end

    def locked
      lock = Lock.load(project.lock_path)
      return lock if lock.version == project.version

      raise Error, "pico.yml の PicoRuby (#{project.version}) が pico.lock (#{lock.version}) と違います。pico lock を回してください"
    end

    # C 拡張を足した project は自分の VM、それ以外は pico を動かしている PicoRuby をそのまま使う
    def vm(lock) = VM.verify(project.build_config? ? host_build.vm(lock) : RbConfig.ruby, lock, @shell)

    def include_mrblib = project.load_path("mrblib").flat_map { |dir| ["-I", dir] }

    def other_vm(name)
      usage_error unless OtherVM::NAMES.include?(name)
      OtherVM.for(name, project, @shell, @env)
    end

    def run_file(args)
      other = args.first == "--vm"
      name, args = args[1], args[2..].to_a if other
      file, *rest = args
      usage_error if file.nil?
      return run_on(other_vm(name), file, rest) if other
      return target.run(file, rest) unless host?

      path = File.expand_path(file, @dir)
      raise Error, "#{file} がありません" unless File.file?(path)

      if project.gemfile?
        @shell.exec("bundle", "picoruby", "exec", "ruby", *include_mrblib, path, *rest, env: bundler_env, chdir: @dir)
      else
        @shell.exec(vm(locked), *include_mrblib, path, *rest, chdir: @dir)
      end
    end

    def run_on(other, file, args)
      path = File.expand_path(file, @dir)
      raise Error, "#{file} がありません" unless File.file?(path)

      command, env = other.command(locked)
      @shell.exec(*command, path, *args, env: env.merge("RUBYLIB" => project.load_path("mrblib").join(":")), chdir: @dir)
    end

    def console
      # picoirb が使う IRB の gem は、入れた PicoRuby にだけ付いてくる
      irb = File.join(File.dirname(VM.verify(RbConfig.ruby, locked, @shell)), "picoirb")
      @shell.exec(irb, *include_mrblib, chdir: @dir)
    end

    def build
      return puts("build するものはありません") unless project.build_config? || project.gemfile?

      if project.build_config?
        lock = locked
        host_build.build(lock)
        VM.verify(host_build.vm(lock), lock, @shell)
        differences = lock.differences(Lock.default.gems.merge(host_build.gems))
        unless differences.empty?
          raise Error, "build に使った gem が pico.lock と違います。意図した変更なら pico lock を回してください\n  #{differences.join("\n  ")}"
        end
      end
      if project.gemfile?
        env = bundler_env
        @shell.run("bundle", "install", env: env, chdir: project.root)
        @shell.run("bundle", "picoruby", "build", env: env, chdir: project.root)
      end
    end

    # picoruby-bundler は自分の VM を作る。PICORUBY があるとそちらを使ってしまう
    def bundler_env = CRuby.env(@shell, project.root, @env).merge("PICORUBY" => nil)

    def lock(args)
      usage_error if args.size > 1 || (args.any? && !project.plugins.key?(args.first))
      default = Lock.default
      tag = "refs/tags/#{project.version}"
      # 注釈付き tag は ^{} の行が commit を指すので先に見る
      refs = @shell.capture("git", "ls-remote", default.source, "#{tag}^{}", tag).lines.map { |line| line.split.reverse }.to_h
      revision = refs["#{tag}^{}"] || refs[tag]
      raise Error, "PicoRuby に #{project.version} という版はありません" if revision.nil?

      picoruby = { "version" => project.version, "source" => default.source, "revision" => revision }
      wasm = default.version == project.version ? default.wasm : Wasm.entry(project.version, @shell)
      $stderr.puts "pico: npm に PicoRuby.wasm #{project.version} が無いので、--vm wasm は使えません" if wasm.nil?
      plugins = lock_plugins(args.first)
      fresh = Lock.new(picoruby, default.gems, wasm, plugins)
      if project.build_config?
        host_build.build(fresh)
        fresh = Lock.new(picoruby, default.gems.merge(host_build.gems), wasm, plugins)
      end
      File.write(project.lock_path, fresh.dump)
      puts "pico.lock を書きました"
    end

    def test(args)
      filter, jobs, other = test_options(args)
      files = Dir[project.path("test", "**", "*_test.rb")]
      if files.none? { |file| File.basename(file).include?(filter.to_s) }
        raise Error, "test に回すものがありません: #{filter || "*_test.rb"}"
      end
      lock = locked
      vm = vm(lock)
      command, env = other ? other.command(lock) : [[vm], {}]
      picotest = Checkout.new(project.path(".pico", "picotest"), @shell)
      picotest.fetch(lock.source, lock.revision, only: "mrbgems/picoruby-picotest")
      parallel = fetch_gem(lock, "picoruby-picotest-parallel", only: "mrblib")

      # path に空白があると picotest が script を起動できないので、project の外に作る
      tmpdir = @shell.capture("mktemp", "-d").strip
      begin
        load_path = [File.join(LIB, "shim"), File.join(parallel.dir, "mrblib")] + project.load_path("mrblib", "lib", "test")
        @shell.run(vm, File.join(LIB, "run_tests.rb"), quiet: true, env: env.merge(
          # picotest は RUBY を shell に渡す
          "RUBY" => command.map { |word| Shell.quote(word) }.join(" "), "RUBYLIB" => load_path.join(":"),
          "PICO_PICOTEST" => File.join(picotest.dir, "mrbgems", "picoruby-picotest", "mrblib"),
          "PICO_TEST_DIR" => project.path("test"), "PICO_TEST_TMPDIR" => tmpdir,
          "PICO_TEST_FILTER" => filter, "PICO_TEST_JOBS" => jobs
        ))
      ensure
        system("rm", "-rf", tmpdir)
      end
    end

    def rake(args)
      lock = locked
      vm = vm(lock)
      picorake = fetch_gem(lock, "picorake")
      # Rakefile の sh "pico" が、同じ名前の editor (macOS の /usr/bin/pico、nano) でなくこの pico に届くようにする
      path = [File.expand_path("../../exe", LIB), @env["PATH"]].compact.join(":")
      @shell.exec(File.join(picorake.dir, "exe", "picorake"), *args, env: { "PICORUBY" => vm, "PATH" => path }, chdir: project.root)
    end

    def help
      puts USAGE
      return if Project.root_of(@dir).nil? || project.plugins.empty?

      puts "\nこの project の plugin:"
      project.plugins.each { |name, source| puts "  pico #{name}  (#{source})" }
    end

    # pico.yml の plugins に書いた repo の exe/pico-NAME を、pico.lock の commit で動かす。
    # 約束: 引数と終了コードはそのまま。PICO_ROOT は project、PICORUBY は PicoRuby、PATH の ruby は CRuby
    def plugin(name, args)
      usage_error if name.nil? || Project.root_of(@dir).nil?
      source = project.plugins[name]
      if source.nil?
        raise Error.new("#{name} というコマンドはありません。plugin なら pico.yml の plugins に「#{name}: owner/repo」と書いて pico lock を回してください\n\n#{USAGE}", 2)
      end
      entry = locked.plugins[name]
      raise Error, "plugin #{name} が pico.lock と違います。pico lock を回してください" if entry.nil? || entry["source"] != source

      env = CRuby.select(@shell, project.root, @env)
      env = env.merge("PICO_ROOT" => project.root, "PICORUBY" => VM.verify(RbConfig.ruby, locked, @shell))
      @shell.exec(fetch_plugin(name, entry), *args, env: env, chdir: @dir)
    end

    def fetch_plugin(name, entry)
      checkout = Checkout.new(project.path(".pico", "plugins", name), @shell)
      checkout.fetch(entry["source"], entry["revision"].to_s)
      command = File.join(checkout.dir, "exe", "pico-#{name}")
      raise Error, "#{entry["source"]} に exe/pico-#{name} (実行できる file) がありません" unless File.executable?(command)

      command
    end

    # 取得元が同じ plugin は、名指しされない限り今の commit のままにする
    def lock_plugins(update)
      old = File.file?(project.lock_path) ? Lock.load(project.lock_path).plugins : {}
      project.plugins.map do |name, source|
        entry = old[name] if name != update && old[name] && old[name]["source"] == source
        entry ||= { "source" => source, "revision" => @shell.capture("git", "ls-remote", source, "HEAD").split.first.to_s }
        fetch_plugin(name, entry)
        [name, entry]
      end.to_h
    end

    def fetch_gem(lock, name, only: nil)
      gem = lock.gems[name]
      raise Error, "pico.lock に #{name} がありません。pico lock を回してください" if gem.nil?

      checkout = Checkout.new(project.path(".pico", name), @shell)
      checkout.fetch(gem["source"], gem["revision"].to_s, only: only)
      checkout
    end

    def test_options(args)
      args = args.dup
      if (index = args.index("--vm"))
        other = other_vm(args.slice!(index, 2)[1])
      end
      jobs = (other ? other.jobs(Etc.nprocessors) : Etc.nprocessors).to_s
      if (index = args.index("-j"))
        jobs = args.slice!(index, 2)[1].to_s
      end
      usage_error if args.size > 1 || args.first.to_s.start_with?("-") || !jobs.match?(/\A[1-9]\d*\z/)
      [args.first, jobs, other]
    end
  end
end
