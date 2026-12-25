require "pico"

# 呼ばれた argv と env を記録するだけの Shell。answers は { argv => 出力 }
class RecordingShell
  attr_reader :calls

  def initialize(answers = {})
    @answers = answers
    @calls = []
  end

  def run(*argv, env: {}, chdir: nil, quiet: false)
    @calls << { argv: argv, env: env, chdir: chdir }
  end
  alias exec run

  def try(*argv, env: {}, chdir: nil) = @answers[argv]
  def capture(*argv, env: {}, chdir: nil) = @answers.fetch(argv)
end

class PicoCase < Picotest::Test
  ROOT = File.expand_path("..", __dir__)

  def setup
    @tmp = `mktemp -d`.strip
    @tmp = File.realpath(@tmp)
  end

  def teardown
    system("rm", "-rf", @tmp)
  end

  def write(path, text = "")
    file = File.join(@tmp, path)
    system("mkdir", "-p", File.dirname(file))
    File.write(file, text)
    file
  end

  def project(target = "host")
    Pico::Scaffold.new("blink", @tmp).create
    write("blink/pico.yml", "target: #{target}\npicoruby: 4.1.0\n")
    Pico::Project.new(File.join(@tmp, "blink"))
  end

  # Pico::Error の message に text が入っていて、status が合うこと
  def assert_error(text, status = 1)
    yield
    assert_equal text, "何も起きなかった"
  rescue Pico::Error => e
    assert_equal text, e.message.include?(text) ? text : e.message
    assert_equal status, e.status
  end

  # 終わりの status と、stdout と stderr を合わせた出力
  def sh(command)
    out = `(#{command}) 2>&1`
    [$?.exitstatus, out]
  end

  def pico(*args, dir: @tmp)
    sh("cd '#{dir}' && PICORUBY='#{ENV["RUBY"]}' '#{ROOT}/exe/pico' #{args.join(" ")}")
  end
end
