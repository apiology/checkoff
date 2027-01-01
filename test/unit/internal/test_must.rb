# frozen_string_literal: true

require 'checkoff/internal/must'
require_relative '../test_helper'

class TestMust < Minitest::Test
  # @return [void]
  def test_must_returns_value
    assert_equal('value', Checkoff::Internal::Must.must('value'))
  end

  # @return [void]
  def test_must_raises_on_nil
    e = assert_raises(TypeError) { Checkoff::Internal::Must.must(nil) }

    assert_equal('Passed nil into must', e.message)
  end
end
