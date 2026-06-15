require_relative "test_helper"

class ParserTest < Minitest::Test
  def test_parses_left_associative_expression
    ast = Keisanjaku::Parser.parse("2×3÷4")

    assert_instance_of Keisanjaku::BinaryNode, ast
    assert_equal :divide, ast.operator
    assert_equal :multiply, ast.left.operator
  end

  def test_accepts_ascii_operators
    ast = Keisanjaku::Parser.parse("2*3/4")

    assert_equal :divide, ast.operator
  end

  def test_converts_cos_to_sin_complement
    ast = Keisanjaku::Parser.parse("cos(60)")

    assert_equal :sin, ast.name
    assert_equal :cos, ast.source_name
    assert_in_delta 30.0, ast.argument, 1e-12
  end

  def test_reports_error_position_for_bad_expression
    error = assert_raises(Keisanjaku::ParseError) { Keisanjaku::Parser.parse("2××3") }

    assert_equal 2, error.position
  end

  def test_rejects_out_of_domain_sine
    error = assert_raises(Keisanjaku::ParseError) { Keisanjaku::Parser.parse("sin(100)") }

    assert_match(/outside/, error.message)
  end
end
