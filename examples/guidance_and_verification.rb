# frozen_string_literal: true

# Example: Using ChaosGuidance and Verification Features
#
# This example demonstrates three key features:
# 1. Providing guidance when defining methods (chaos_guidance)
# 2. Adding guidance to existing methods (additional_chaos_guidance)
# 3. Verifying method outputs with optional auto-fix (verify!)

require "chaos_to_the_rescue"

# Configure the gem
ChaosToTheRescue.configure do |config|
  config.enabled = true
  config.auto_define_methods = true
  config.allow_everything!
  config.openai_api_key = ENV["OPENAI_API_KEY"] # or use ENV variable
end

# Example 1: Provide guidance when defining methods
# ==================================================
class Calculator
  include ChaosToTheRescue::ChaosRescue
  chaos_rescue_enabled!

  # Add guidance BEFORE the method is generated
  # This helps the LLM understand edge cases and requirements
  chaos_guidance :pow, <<~GUIDANCE
    This method should correctly handle negative bases:
    - Negative base with even exponent should return positive: (-5)^2 = 25
    - Negative base with odd exponent should return negative: (-5)^3 = -125

    Common mistake: Using base.abs which always returns positive results.
    Correct approach: Use base ** exponent directly.
  GUIDANCE

  # When this method is generated, the LLM will see the guidance above
  # and create a correct implementation
end

# Example 2: Add guidance to existing methods
# ============================================
class ScientificCalculator
  include ChaosToTheRescue::ChaosRescue
  chaos_rescue_enabled!

  # Already defined method with a bug
  def sqrt(n)
    Math.sqrt(n) # Bug: doesn't handle negative numbers
  end

  # Add guidance after the method is defined
  # This is useful for documenting expected behavior for verification
  additional_chaos_guidance :sqrt, <<~GUIDANCE
    For negative inputs, this should return a complex number:
    sqrt(-4) should return (0+2i), not NaN or raise an error.

    Use Complex math when input is negative.
  GUIDANCE
end

# You can also add global guidance in configuration
ChaosToTheRescue.configure do |config|
  config.method_guidance[:divide] = <<~GUIDANCE
    Handle division by zero gracefully:
    - Return Float::INFINITY for positive numerator
    - Return -Float::INFINITY for negative numerator
    - Return Float::NAN for 0/0
  GUIDANCE
end

# Example 3: Verify method outputs
# =================================

# 3a. Simple verification without auto-fix
puts "=== Example 3a: Simple Verification ==="
result = Calculator.verify_chaos(:pow, -5, 2)

if result.passed?
  puts "✓ Method works correctly!"
  puts "  Diagnosis: #{result.diagnosis}"
else
  puts "✗ Method has issues:"
  puts "  Diagnosis: #{result.diagnosis}"
  puts "  Suggestion: #{result.suggestion}"
  puts "  Actual result: #{result.actual_result}"
end

# 3b. Verification with auto-fix enabled
puts "\n=== Example 3b: Verification with Auto-Fix ==="
calc = ScientificCalculator.new

# This will verify the method and automatically apply a fix if needed
result = ScientificCalculator.verify_chaos(:sqrt, -4, auto_apply: true)

if result.failed?
  puts "✗ Original implementation was incorrect"
  puts "  Diagnosis: #{result.diagnosis}"
  puts "🔧 Fix has been automatically applied!"
  puts "  Fixed code:\n#{result.fixed_code}"

  # Try again with the fixed implementation
  new_result = calc.sqrt(-4)
  puts "  New result: #{new_result}"
end

# 3c. Verification using block syntax
puts "\n=== Example 3c: Block-based Verification ==="

# More convenient syntax for one-off verifications
result = ChaosToTheRescue.verify do
  Calculator.new.pow(-5, 3)
end

puts result.passed? ? "✓ Passed" : "✗ Failed: #{result.diagnosis}"

# 3d. Verification with auto-fix using block syntax
puts "\n=== Example 3d: Block-based Verification with Auto-Fix ==="

result = ChaosToTheRescue.verify(auto_apply: true) do
  Calculator.new.pow(-5, 2)
end

if result.failed?
  puts "Method was incorrect and has been fixed!"
  puts "Actual result was: #{result.actual_result}"
end

# Example 4: Comprehensive workflow
# ==================================
puts "\n=== Example 4: Comprehensive Workflow ==="

class MathLibrary
  include ChaosToTheRescue::ChaosRescue
  chaos_rescue_enabled!

  # Step 1: Add guidance for a method that will be generated
  chaos_guidance :factorial, <<~GUIDANCE
    Calculate factorial recursively or iteratively.
    - factorial(0) = 1
    - factorial(1) = 1
    - factorial(5) = 120
    - Should handle negative inputs by raising ArgumentError
    - Should handle large inputs efficiently (consider iterative approach)
  GUIDANCE

  chaos_guidance :fibonacci, <<~GUIDANCE
    Calculate the nth Fibonacci number.
    - fibonacci(0) = 0
    - fibonacci(1) = 1
    - fibonacci(10) = 55
    - Use memoization or dynamic programming for efficiency
  GUIDANCE
end

# Step 2: Call the methods (they'll be generated with guidance)
math = MathLibrary.new

begin
  result1 = math.factorial(5)
  puts "factorial(5) = #{result1}"
rescue => e
  puts "Error: #{e.message}"
end

begin
  result2 = math.fibonacci(10)
  puts "fibonacci(10) = #{result2}"
rescue => e
  puts "Error: #{e.message}"
end

# Step 3: Verify the implementations
puts "\nVerifying implementations..."

verification1 = MathLibrary.verify_chaos(:factorial, 5)
puts "factorial verification: #{verification1.passed? ? "✓" : "✗"}"
puts "  Diagnosis: #{verification1.diagnosis}"

verification2 = MathLibrary.verify_chaos(:fibonacci, 10, auto_apply: true)
puts "fibonacci verification: #{verification2.passed? ? "✓" : "✗ (auto-fixed)"}"
puts "  Diagnosis: #{verification2.diagnosis}"

# Example 5: Testing edge cases
# ==============================
puts "\n=== Example 5: Testing Edge Cases ==="

class EdgeCaseCalculator
  include ChaosToTheRescue::ChaosRescue
  chaos_rescue_enabled!

  chaos_guidance :safe_divide, <<~GUIDANCE
    Division with edge case handling:
    - safe_divide(10, 2) = 5.0
    - safe_divide(10, 0) should return nil or Float::INFINITY (not raise error)
    - safe_divide(-10, 0) should return -Float::INFINITY
    - safe_divide(0, 0) should return nil or Float::NAN
  GUIDANCE

  def safe_divide(a, b)
    # Intentionally buggy - doesn't handle division by zero
    a / b
  end
end

# Verify with specific test cases
puts "Testing safe_divide(10, 0)..."
result = ChaosToTheRescue.verify do
  EdgeCaseCalculator.new.safe_divide(10, 0)
end

if result.failed?
  puts "✗ Edge case not handled:"
  puts "  #{result.diagnosis}"
  puts "  Suggestion: #{result.suggestion}"
end

puts "\n" + "=" * 60
puts "Examples complete!"
puts "=" * 60
puts "\nKey takeaways:"
puts "1. Use 'chaos_guidance' to provide hints for method generation"
puts "2. Use 'additional_chaos_guidance' (alias) for existing methods"
puts "3. Use 'verify_chaos' or 'ChaosToTheRescue.verify' to check outputs"
puts "4. Use 'auto_apply: true' to automatically fix incorrect implementations"
puts "5. Guidance helps LLMs understand edge cases and requirements"
