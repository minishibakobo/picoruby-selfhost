require "pico_test_helper"

# network を使わず、手元に作った本物の git repo を相手にする
class CheckoutTest < PicoCase
  def setup
    super
    @source = "file://#{@tmp}/source"
    write("source/lib/a.rb", "1")
    write("source/other/b.rb", "1")
    @old = commit("source")
    write("source/lib/a.rb", "2")
    @new = commit("source")
    @checkout = Pico::Checkout.new("#{@tmp}/work", Pico::Shell.new)
  end

  def commit(dir)
    sh("cd '#{@tmp}/#{dir}' && git init -q . && git config uploadpack.allowAnySHA1InWant true && git config uploadpack.allowFilter true && " \
       "git add -A && git -c user.name=t -c user.email=t@example.com commit -qm t")
    `git -C '#{@tmp}/#{dir}' rev-parse HEAD`.strip
  end

  def test_fetch_and_move
    @checkout.fetch(@source, @old)
    assert_equal "1", File.read("#{@tmp}/work/lib/a.rb")
    @checkout.fetch(@source, @new)
    assert_equal "2", File.read("#{@tmp}/work/lib/a.rb")
    assert_equal({ "source" => @source, "revision" => @new }, @checkout.entry)
  end

  def test_fetch_one_directory
    @checkout.fetch(@source, @new, only: "lib")
    assert_equal [true, false], [File.exist?("#{@tmp}/work/lib/a.rb"), File.exist?("#{@tmp}/work/other")]
  end

  def test_keeps_changes
    @checkout.fetch(@source, @old)
    write("work/lib/a.rb", "mine")
    [@old, @new].each { |revision| assert_error("lib/a.rb") { @checkout.fetch(@source, revision) } }
    assert_equal "mine", File.read("#{@tmp}/work/lib/a.rb")
  end

  # 2つ目の project は、取りに行かずに手元の写しから始める
  def test_starts_from_the_kept_copy
    kept = "#{@tmp}/cache/pico"
    Pico::Checkout.new("#{@tmp}/first", Pico::Shell.new, keep: kept).fetch(@source, @new)
    sh("mv '#{@tmp}/source' '#{@tmp}/gone'")
    second = Pico::Checkout.new("#{@tmp}/second", Pico::Shell.new, keep: kept)
    second.fetch(@source, @new)
    assert_equal ["2", @new], [File.read("#{@tmp}/second/lib/a.rb"), second.entry["revision"]]
    assert_equal [@new], Dir.children(kept)
  end

  def test_a_changed_copy_is_fetched_again
    kept = "#{@tmp}/cache"
    Pico::Checkout.new("#{@tmp}/first", Pico::Shell.new, keep: kept).fetch(@source, @new)
    write("cache/#{@new}/lib/a.rb", "changed")
    Pico::Checkout.new("#{@tmp}/second", Pico::Shell.new, keep: kept).fetch(@source, @new)
    assert_equal ["2", "2"], [File.read("#{@tmp}/second/lib/a.rb"), File.read("#{kept}/#{@new}/lib/a.rb")]
  end

  def test_continues_an_interrupted_fetch
    sh("git init -q '#{@tmp}/work' && git -C '#{@tmp}/work' remote add origin '#{@source}'")
    @checkout.fetch(@source, @new)
    assert_equal "2", File.read("#{@tmp}/work/lib/a.rb")
  end
end
