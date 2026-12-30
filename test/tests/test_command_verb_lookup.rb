require 'test_helper'

class TestCommandVerbLookup < Test::Unit::TestCase

  def test_local_alias_wins_only_when_the_arguments_match
    run_test_with_prefix_and_suffix_as('wizard') do
      parent = create(NOTHING)
      child = create(parent)
      add_verb(parent, [player, 'xd', 'inspect'], ['this', 'any', 'any'])
      set_verb_code(parent, 'inspect', ['notify(player, "inherited");'])
      add_verb(child, [player, 'd', 'examine insp*ect'], ['this', 'none', 'none'])
      set_verb_code(child, 'examine', ['notify(player, "local");'])

      assert_equal 'local', command("INSP #{child}")
      assert_equal 'local', command("inspect #{child}")
      assert_equal 'inherited', command("inspect #{child} with me")
      assert_equal 'local', command("inspect #{child}")
    end
  end

  def test_command_lookup_follows_ancestor_order_after_a_local_miss
    run_test_with_prefix_and_suffix_as('wizard') do
      root = create(NOTHING)
      left = create(root)
      right = create(root)
      child = create(NOTHING)
      assert_equal 0, chparents(child, [left, right])
      add_verb(root, [player, 'd', 'probe'], ['this', 'none', 'none'])
      set_verb_code(root, 'probe', ['notify(player, "root");'])
      add_verb(right, [player, 'd', 'probe'], ['this', 'none', 'none'])
      set_verb_code(right, 'probe', ['notify(player, "right");'])

      assert_equal 'root', command("probe #{child}")
      assert_equal 0, chparents(child, [right, left])
      assert_equal 'right', command("probe #{child}")
    end
  end

end
