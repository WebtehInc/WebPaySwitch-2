require 'rspec/expectations'


# def assert_equal_hashes exp, act, message = "false should be truthy", options = {}
RSpec::Matchers.define :match_hash do |expected|
  except = options.delete(:except) || []
  except = [except] unless except.is_a?(Array)

  exp = exp.with_indifferent_access.except(*except) if exp.is_a?(Hash)
  act = act.with_indifferent_access.except(*except) if act.is_a?(Hash)

  if exp == act
    assert true, "#{message}:  YAAAY ! you da man you beautiful!"
    return
  end

  subtract = lambda{|a, b| a.slice(*(a.keys-b.keys))}

  act_exp = subtract[act, exp]
  flunk "#{message}: actual hash has some extra keys\n\nextra keys: #{act_exp}\n\nEXP: #{exp}\nACT: #{act}" if act_exp.any?

  exp_act = subtract[exp, act]
  flunk "#{message}: expected hash has some extra keys\n\nextra keys: #{exp_act}\n\nEXP: #{exp}\nACT: #{act}" if exp_act.any?

  diffing_keys = exp.filter{|k, v| act[k] != v}.keys
  exp_diffing_els = exp.slice(*diffing_keys)
  act_diffing_els = act.slice(*diffing_keys)
  flunk "#{message}: some elements differ\n\nUnexpected elements:\n  EXP (part): #{exp_diffing_els}\n  ACT (part): #{act_diffing_els}\n\nFull hashes:\n  EXP: #{exp}\n  ACT: #{act}"

  # let's binding.pry this thing if it happens, but not on travis
  nondeterministic_fail{ flunk }
end
