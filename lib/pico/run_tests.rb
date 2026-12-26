require "picotest"
require "picotest-parallel"

runner = Picotest::Runner.new(ENV["PICO_TEST_DIR"], filter: ENV["PICO_TEST_FILTER"], tmpdir: ENV["PICO_TEST_TMPDIR"])
failed = runner.run_parallel(jobs: ENV["PICO_TEST_JOBS"].to_i)
if failed != 0
  # 落ちた test の stderr。picotest は file の場所だけを言い、pico は終わるとその directory を消す
  Dir["#{ENV["PICO_TEST_TMPDIR"]}/*_error"].sort.each do |file|
    text = File.read(file)
    puts "\n#{File.basename(file, "_error")} の stderr:\n#{text}" unless text.empty?
  end
end
exit(failed == 0 ? 0 : 1)
