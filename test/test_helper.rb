require "fileutils"
require "minitest/autorun"
require "tmpdir"
require_relative "../lib/pico"

# 呼ばれた argv と env を記録するだけの Shell。capture の答えは { argv => 出力 } で渡す
class RecordingShell
  Call = Data.define(:argv, :env, :chdir)

  attr_reader :calls

  def initialize(answers = {}, &on_run)
    @answers = answers
    @on_run = on_run
    @calls = []
  end

  def run(*argv, env: {}, chdir: nil)
    @calls << Call.new(argv:, env:, chdir:)
    @on_run&.call(argv)
  end
  alias exec run

  def capture(*argv, chdir: nil) = @answers.fetch(argv)
end

class PicoTestCase < Minitest::Test
  def setup
    @tmp = File.realpath(Dir.mktmpdir)
  end

  def teardown
    FileUtils.rm_rf(@tmp)
  end

  def write(path, text = "")
    file = File.join(@tmp, path)
    FileUtils.mkdir_p(File.dirname(file))
    File.write(file, text)
    file
  end

  def project(target = "host", name = "blink")
    Pico::Scaffold.new(name, @tmp).create
    settings = File.join(@tmp, name, "pico.yml")
    File.write(settings, File.read(settings).sub("target: host", "target: #{target}"))
    Pico::Project.new(File.join(@tmp, name))
  end
end
