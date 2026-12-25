# PicoRuby の VM で走る mruby ソースコード。CRuby からは読み込まない
require "picotest"
require "picotest-parallel"

runner = Picotest::Runner.new(ENV["PICO_TEST_DIR"], filter: ENV["PICO_TEST_FILTER"], tmpdir: ENV["PICO_TEST_TMPDIR"])
exit(runner.run_parallel(jobs: ENV["PICO_TEST_JOBS"].to_i) == 0 ? 0 : 1)
