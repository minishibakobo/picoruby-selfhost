require "__name__"

class __Name__Test < Picotest::Test
  def test_message
    assert_equal "hello from __name__", __Name__.new.message
  end
end
