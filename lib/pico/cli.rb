require "etc"
require "optparse"
require "tmpdir"

module Pico
  class CLI
    USAGE = <<~TEXT
      使い方:
        pico new NAME               project を作る
        pico lock                   pico.yml と build_config/host.rb から pico.lock を書き直す
        pico build                  pico.yml の target 向けに build する
        pico run FILE [ARGS]        target で FILE を動かす (rp2040 / esp32 は FILE [SECONDS])
        pico test [FILTER] [-j N]   ホストの VM でテストを回す
        pico flash                  板に焼く
        pico console                target の shell を開く
        pico rake [ARGS]            Rakefile の task を picorake で回す
    TEXT
    RUN_TESTS = File.expand_path("vm/run_tests.rb", __dir__)

    def initialize(shell: Shell.new, dir: Dir.pwd, env: ENV, platform: RUBY_PLATFORM)
      @shell = shell
      @dir = dir
      @env = env
      @platform = platform
    end

    def run(argv)
      command, *args = argv
      case command
      when "new" then create(args)
      when "lock" then no_args(args) { lock }
      when "build" then no_args(args) { build }
      when "run" then run_file(args)
      when "test" then test(args)
      when "flash" then no_args(args) { target.flash }
      when "console" then no_args(args) { target.console }
      when "rake" then rake(args)
      when "help", "--help", "-h" then puts USAGE
      else usage_error
      end
      0
    rescue Error => e
      warn "pico: #{e.message}"
      e.status
    rescue Interrupt
      130
    end

    private

    def usage_error = raise(Error.new(USAGE, status: 2))

    def no_args(args)
      usage_error unless args.empty?
      yield
    end

    def project = @project ||= Project.find(@dir)
    def checkout = @checkout ||= Checkout.new(project, @shell)
    def target = Targets.for(project, @shell, env: @env, platform: @platform)

    def create(args)
      usage_error unless args.size == 1
      name = args.first
      Scaffold.new(name, @dir).create.each { |file| puts "  #{name}/#{file}" }
      puts <<~TEXT

        次にすること:
          cd #{name}
          pico test          # 初回は PicoRuby の取得と build で数分かかる
          pico build         # main.rb を動かす VM を作る (初回は数分)
          pico run main.rb
      TEXT
    end

    def lock
      revision = checkout.resolve(project.source, project.revision)
      checkout.fetch(project.source, revision)
      checkout.build(revision)
      File.write(project.lock_path, checkout.record(project.source, revision).dump)
      puts "pico.lock を書きました"
    end

    # ロックと設定の食い違いは、時間のかかる取得と build の前に見つける
    def locked
      lock = Lock.load(project.lock_path)
      pinned = project.revision.match?(Checkout::SHA)
      if project.source != lock.source || (pinned && project.revision != lock.revision)
        raise Error, "pico.yml の PicoRuby が pico.lock と違います。pico lock を回してください"
      end
      lock
    end

    def build_vm(lock)
      checkout.fetch(lock.source, lock.revision)
      checkout.build(lock.revision)
      differences = lock.differences(checkout.record(lock.source, lock.revision))
      return if differences.empty?

      raise Error, "build に使ったものが pico.lock と違います。意図した変更なら pico lock を回してください\n  #{differences.join("\n  ")}"
    end

    def build
      lock = locked
      build_vm(lock) if target.host?
      target.build(lock)
    end

    def run_file(args)
      file, *rest = args
      usage_error if file.nil?
      target.run(file, rest)
    end

    def test(args)
      jobs = Etc.nprocessors
      filters = OptionParser.new { |options| options.on("-j N", Integer) { |n| jobs = n } }.parse(args)
      usage_error if filters.size > 1 || jobs < 1
      if Dir[project.path("test", "**", "*_test.rb")].none? { |file| File.basename(file).include?(filters.first.to_s) }
        raise Error, "test に回すものがありません: #{filters.first || "*_test.rb"}"
      end
      build_vm(locked)
      Dir.mktmpdir("pico-test") do |tmpdir|
        @shell.run(project.vm, RUN_TESTS, env: {
          "RUBY" => project.vm, "PICO_TEST_DIR" => project.path("test"), "PICO_TEST_TMPDIR" => tmpdir,
          "PICO_TEST_FILTER" => filters.first, "PICO_TEST_JOBS" => jobs.to_s
        })
      end
    rescue OptionParser::ParseError
      usage_error
    end

    def rake(args)
      raise Error, "picorake がまだありません。先に pico test を回してください" unless File.executable?(project.picorake)

      @shell.exec(project.picorake, *args, chdir: project.root)
    end
  end
end
