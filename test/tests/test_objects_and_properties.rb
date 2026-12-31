require 'test_helper'

class TestObjectsAndProperties < Test::Unit::TestCase

  def setup
    run_test_as('programmer') do
      @obj = simplify(command(%Q|; o = create($nothing); o.r = 1; o.w = 1; return o;|))
    end
  end

  ## Must redefine this because anonymous objects can't be
  ## passed in/out/through Ruby-space.
  def create(parents = nil, *args)
    case parents
    when Array
      parents = '{' + parents.map { |p| obj_ref(p) }.join(', ') + '}'
    else
      parents = obj_ref(parents)
    end

    p = rand(36**5).to_s(36)

    unless args.empty?
      args = args.map { |a| value_ref(a) }.join(', ')
      simplify(command(%Q|; add_property(#{@obj}, "_#{p}", create(#{parents}, #{args}), {player, "rw"}); return "#{@obj}._#{p}";|))
    else
      simplify(command(%Q|; add_property(#{@obj}, "_#{p}", create(#{parents}), {player, "rw"}); return "#{@obj}._#{p}";|))
    end
  end

  ## Must redefine this because anonymous objects can't be
  ## passed in/out/through Ruby-space.
  def create(parents, *args)
    case parents
    when Array
      parents = '{' + parents.map { |p| obj_ref(p) }.join(', ') + '}'
    else
      parents = obj_ref(parents)
    end

    p = rand(36**5).to_s(36)

    owner = nil
    anon = nil

    unless args.empty?
      if args.length > 1
        owner, anon = *args
      elsif args[0].kind_of? Numeric
        anon = args[0]
      else
        owner = args[0]
      end
    end

    if !owner.nil? and !anon.nil?
      simplify(command(%Q|; add_property(#{@obj}, "_#{p}", create(#{parents}, #{obj_ref(owner)}, #{value_ref(anon)}), {player, "rw"}); return "#{@obj}._#{p}";|))
    elsif !owner.nil?
      simplify(command(%Q|; add_property(#{@obj}, "_#{p}", create(#{parents}, #{obj_ref(owner)}), {player, "rw"}); return "#{@obj}._#{p}";|))
    elsif !anon.nil?
      simplify(command(%Q|; add_property(#{@obj}, "_#{p}", create(#{parents}, #{value_ref(anon)}), {player, "rw"}); return "#{@obj}._#{p}";|))
    else
      simplify(command(%Q|; add_property(#{@obj}, "_#{p}", create(#{parents}), {player, "rw"}); return "#{@obj}._#{p}";|))
    end
  end

  def typeof(*args)
    simplify(command(%Q|; return typeof(#{args.join(', ')});|))
  end

  SCENARIOS = [
    [:object, 0],
    [:anonymous, 1]
  ]

  ## Anonymous objects cannot have verbs or properties added to them, so a
  ## test that reaches one of those built-ins only runs the permanent object
  ## scenario; the anonymous half could not exercise what it is asserting.
  PERMANENT_SCENARIOS = [
    [:object, 0]
  ]

  ## These built-ins take a permanent object only.  Reading and clearing
  ## property values on an anonymous one is covered by the tests below.
  def test_that_property_builtins_reject_anonymous_objects
    run_test_as('programmer') do
      o = create(:anonymous, 1)
      assert_equal E_TYPE, add_property(o, 'foobar', 0, [player, ''])
      assert_equal E_TYPE, delete_property(o, 'foobar')
      assert_equal E_TYPE, set_property_info(o, 'foobar', [player, ''])
    end
  end

  ## add_property

  def test_that_add_property_works_on_objects
    PERMANENT_SCENARIOS.each do |args|
      run_test_as('programmer') do
        o = create(*args)
        r = add_property(o, 'foobar', 0, ['player', ''])
        assert_not_equal E_TYPE, r
        assert_not_equal E_INVARG, r
        assert_not_equal E_PERM, r
        assert_equal 'abc', set(o, 'foobar', 'abc')
        assert_equal 'abc', get(o, 'foobar')
      end
    end
  end

  def test_that_add_property_fails_if_the_owner_is_not_valid
    PERMANENT_SCENARIOS.each do |args|
      run_test_as('programmer') do
        o = create(*args)
        assert_equal E_INVARG, add_property(o, 'foobar', 0, [:nothing, ''])
      end
    end
  end

  def test_that_add_property_fails_if_the_perms_are_garbage
    PERMANENT_SCENARIOS.each do |args|
      run_test_as('programmer') do
        o = create(*args)
        assert_equal E_INVARG, add_property(o, 'foobar', 0, ['player', 'abc'])
      end
    end
  end

  def test_that_add_property_fails_if_the_object_is_not_valid
    PERMANENT_SCENARIOS.each do |args|
      run_test_as('programmer') do
        o = create(*args)
        recycle(o)
        assert_equal E_INVARG, add_property(o, 'foobar', 0, ['player', ''])
      end
    end
  end

  def test_that_add_property_fails_if_the_property_is_built_in
    PERMANENT_SCENARIOS.each do |args|
      run_test_as('programmer') do
        o = create(*args)
        assert_equal E_INVARG, add_property(o, 'name', 0, ['player', ''])
      end
    end
  end

  def test_that_add_property_fails_if_the_property_is_already_defined_on_an_ancestor
    PERMANENT_SCENARIOS.each do |args|
      run_test_as('programmer') do
        o = simplify(command(%Q|; return create($nothing);|))
        add_property(o, 'foobar', 123, ['player', ''])
        p = create(o, args[1])
        assert_equal E_INVARG, add_property(p, 'foobar', 0, ['player', ''])
      end
    end
  end

  # only permanent objects can have descendants

  def test_that_add_property_fails_if_the_property_is_already_defined_on_a_descendant
    run_test_as('programmer') do
      x = simplify(command(%Q|; return create($nothing);|))
      o = simplify(command(%Q|; return create(#{x});|))
      add_property(o, 'foobar', 0, ['player', 'rw'])
      assert_equal E_INVARG, add_property(x, 'foobar', 0, ['player', ''])
    end
  end

  def test_that_add_property_fails_if_the_programmer_does_not_have_write_permission
    PERMANENT_SCENARIOS.each do |args|
      o = nil
      run_test_as('programmer') do
        o = create(*args)
        set(o, 'w', 0)
      end
      run_test_as('programmer') do
        assert_equal E_PERM, add_property(o, 'foobar', 0, ['player', ''])
      end
    end
  end

  def test_that_add_property_succeeds_if_the_programmer_has_write_permission
    PERMANENT_SCENARIOS.each do |args|
      o = nil
      run_test_as('programmer') do
        o = create(*args)
        set(o, 'w', 1)
      end
      run_test_as('programmer') do
        assert_not_equal E_PERM, add_property(o, 'foobar', 0, ['player', ''])
      end
    end
  end

  def test_that_add_property_succeeds_if_the_programmer_is_a_wizard
    PERMANENT_SCENARIOS.each do |args|
      o = nil
      run_test_as('programmer') do
        o = create(*args)
        set(o, 'w', 0)
      end
      run_test_as('wizard') do
        assert_not_equal E_PERM, add_property(o, 'foobar', 0, ['player', ''])
      end
    end
  end

  def test_that_add_property_fails_if_the_programmer_is_not_the_owner_specified_in_propinfo
    PERMANENT_SCENARIOS.each do |args|
      run_test_as('programmer') do
        o = create(*args)
        assert_equal E_PERM, add_property(o, 'foobar', 0, [:system, ''])
      end
    end
  end

  def test_that_add_property_succeeds_if_the_programmer_is_the_owner_specified_in_propinfo
    PERMANENT_SCENARIOS.each do |args|
      run_test_as('programmer') do
        o = create(*args)
        assert_not_equal E_PERM, add_property(o, 'foobar', 0, [player, ''])
      end
    end
  end

  def test_that_add_property_sets_the_owner_if_the_programmer_is_a_wizard
    PERMANENT_SCENARIOS.each do |args|
      run_test_as('wizard') do
        o = create(*args)
        assert_not_equal E_PERM, add_property(o, 'foobar', 0, [:system, ''])
      end
    end
  end

  ## delete_property

  def test_that_delete_property_works_on_objects
    PERMANENT_SCENARIOS.each do |args|
      run_test_as('programmer') do
        o = create(*args)
        add_property(o, 'foobar', 0, ['player', ''])
        r = delete_property(o, 'foobar')
        assert_not_equal E_TYPE, r
        assert_not_equal E_INVARG, r
        assert_not_equal E_PERM, r
        assert_not_equal E_PROPNF, r
      end
    end
  end

  def test_that_delete_property_fails_if_the_object_is_not_valid
    PERMANENT_SCENARIOS.each do |args|
      run_test_as('programmer') do
        o = create(*args)
        recycle(o)
        assert_equal E_INVARG, delete_property(o, 'foobar')
      end
    end
  end

  def test_that_delete_property_fails_if_the_property_does_not_exist
    PERMANENT_SCENARIOS.each do |args|
      run_test_as('programmer') do
        o = create(*args)
        assert_equal E_PROPNF, delete_property(o, 'foobar')
      end
    end
  end

  def test_that_delete_property_fails_if_the_property_is_built_in
    PERMANENT_SCENARIOS.each do |args|
      run_test_as('programmer') do
        o = create(*args)
        assert_equal E_PROPNF, delete_property(o, 'name')
      end
    end
  end

  def test_that_delete_property_fails_if_the_programmer_does_not_have_write_permission
    PERMANENT_SCENARIOS.each do |args|
      o = nil
      run_test_as('programmer') do
        o = create(*args)
        add_property(o, 'foobar', 0, ['player', ''])
        set(o, 'w', 0)
      end
      run_test_as('programmer') do
        assert_equal E_PERM, delete_property(o, 'foobar')
      end
    end
  end

  def test_that_delete_property_succeeds_if_the_programmer_has_write_permission
    PERMANENT_SCENARIOS.each do |args|
      o = nil
      run_test_as('programmer') do
        o = create(*args)
        add_property(o, 'foobar', 0, ['player', ''])
        set(o, 'w', 1)
      end
      run_test_as('programmer') do
        assert_not_equal E_PERM, delete_property(o, 'foobar')
      end
    end
  end

  def test_that_delete_property_succeeds_if_the_programmer_is_a_wizard
    PERMANENT_SCENARIOS.each do |args|
      o = nil
      run_test_as('programmer') do
        o = create(*args)
        add_property(o, 'foobar', 0, ['player', ''])
        set(o, 'w', 0)
      end
      run_test_as('wizard') do
        assert_not_equal E_PERM, delete_property(o, 'foobar')
      end
    end
  end

  ## is_clear_property

  def test_that_is_clear_property_works_on_objects
    SCENARIOS.each do |args|
      run_test_as('programmer') do
        o = simplify(command(%Q|; return create($nothing);|))
        add_property(o, 'foobar', 123, ['player', ''])
        p = create(o, args[1])
        assert_equal 1, is_clear_property(p, 'foobar')
        set(p, 'foobar', 'hello')
        assert_equal 0, is_clear_property(p, 'foobar')
      end
    end
  end

  def test_that_is_clear_property_fails_if_the_object_is_not_valid
    SCENARIOS.each do |args|
      run_test_as('programmer') do
        o = create(*args)
        recycle(o)
        assert_equal E_INVARG, is_clear_property(o, 'foobar')
      end
    end
  end

  def test_that_is_clear_property_fails_if_the_property_does_not_exist
    SCENARIOS.each do |args|
      run_test_as('programmer') do
        o = create(*args)
        assert_equal E_PROPNF, is_clear_property(o, 'foobar')
      end
    end
  end

  def test_that_is_clear_property_returns_false_if_the_property_is_built_in
    SCENARIOS.each do |args|
      run_test_as('programmer') do
        o = create(*args)
        assert_equal 0, is_clear_property(o, 'name')
      end
    end
  end

  def test_that_is_clear_property_returns_false_if_called_on_the_definer
    PERMANENT_SCENARIOS.each do |args|
      run_test_as('programmer') do
        o = create(*args)
        add_property(o, 'foobar', 0, ['player', ''])
        assert_equal 0, is_clear_property(o, 'foobar')
      end
    end
  end

  def test_that_is_clear_property_fails_if_the_programmer_does_not_have_read_permission
    SCENARIOS.each do |args|
      p = nil
      run_test_as('programmer') do
        o = simplify(command(%Q|; return create($nothing);|))
        add_property(o, 'foobar', 0, ['player', ''])
        p = create(o, args[1])
      end
      run_test_as('programmer') do
        assert_equal E_PERM, is_clear_property(p, 'foobar')
      end
    end
  end

  def test_that_is_clear_property_succeeds_if_the_programmer_has_read_permission
    SCENARIOS.each do |args|
      p = nil
      run_test_as('programmer') do
        o = simplify(command(%Q|; return create($nothing);|))
        add_property(o, 'foobar', 0, ['player', 'r'])
        p = create(o, args[1])
      end
      run_test_as('programmer') do
        assert_not_equal E_PERM, is_clear_property(p, 'foobar')
      end
    end
  end

  def test_that_is_clear_property_succeeds_if_the_programmer_is_a_wizard
    SCENARIOS.each do |args|
      p = nil
      run_test_as('programmer') do
        o = simplify(command(%Q|; return create($nothing);|))
        add_property(o, 'foobar', 0, ['player', ''])
        p = create(o, args[1])
      end
      run_test_as('wizard') do
        assert_not_equal E_PERM, is_clear_property(p, 'foobar')
      end
    end
  end

  ## clear_property

  # The implementation of `clear_property()' isn't perfectly
  # consistent with the documentation in the standard server.
  # Specifically, non-wizard, non-owners can't clear a property, even
  # if the property is writable -- contrary to what the docs say.
  # Stunt fixes this inconsistency.

  def test_that_clear_property_works_on_objects
    SCENARIOS.each do |args|
      run_test_as('programmer') do
        o = simplify(command(%Q|; return create($nothing);|))
        add_property(o, 'foobar', 123, ['player', ''])
        p = create(o, args[1])
        set(p, 'foobar', 'hello')
        assert_equal 'hello', get(p, 'foobar')
        clear_property(p, 'foobar')
        assert_equal 123, get(p, 'foobar')
      end
    end
  end

  def test_that_clear_property_fails_if_the_object_is_not_valid
    SCENARIOS.each do |args|
      run_test_as('programmer') do
        o = create(*args)
        recycle(o)
        assert_equal E_INVARG, clear_property(o, 'foobar')
      end
    end
  end

  def test_that_clear_property_fails_if_the_property_does_not_exist
    SCENARIOS.each do |args|
      run_test_as('programmer') do
        o = create(*args)
        assert_equal E_PROPNF, clear_property(o, 'foobar')
      end
    end
  end

  def test_that_clear_property_raises_an_error_if_the_property_is_built_in
    SCENARIOS.each do |args|
      run_test_as('programmer') do
        o = create(*args)
        assert_equal E_PERM, clear_property(o, 'name')
      end
    end
  end

  def test_that_clear_property_raises_an_error_if_called_on_the_definer
    PERMANENT_SCENARIOS.each do |args|
      run_test_as('programmer') do
        o = create(*args)
        add_property(o, 'foobar', 0, ['player', ''])
        assert_equal E_INVARG, clear_property(o, 'foobar')
      end
    end
  end

  def test_that_clear_property_fails_if_the_programmer_does_not_have_write_permission
    SCENARIOS.each do |args|
      p = nil
      run_test_as('programmer') do
        o = simplify(command(%Q|; return create($nothing);|))
        add_property(o, 'foobar', 0, ['player', ''])
        p = create(o, args[1])
      end
      run_test_as('programmer') do
        assert_equal E_PERM, clear_property(p, 'foobar')
      end
    end
  end

  def test_that_clear_property_succeeds_if_the_programmer_has_write_permission
    SCENARIOS.each do |args|
      p = nil
      run_test_as('programmer') do
        o = simplify(command(%Q|; return create($nothing);|))
        add_property(o, 'foobar', 0, ['player', 'w'])
        p = create(o, args[1])
      end
      run_test_as('programmer') do
        assert_not_equal E_PERM, clear_property(p, 'foobar')
      end
    end
  end

  def test_that_clear_property_succeeds_if_the_programmer_is_a_wizard
    SCENARIOS.each do |args|
      p = nil
      run_test_as('programmer') do
        o = simplify(command(%Q|; return create($nothing);|))
        add_property(o, 'foobar', 0, ['player', ''])
        p = create(o, args[1])
      end
      run_test_as('wizard') do
        assert_not_equal E_PERM, clear_property(p, 'foobar')
      end
    end
  end

  ## property_info

  def test_that_property_info_works_on_objects
    PERMANENT_SCENARIOS.each do |args|
      run_test_as('programmer') do
        o = create(*args)
        add_property(o, 'foobar', 0, [player, 'rw'])
        assert_equal [player, 'rw'], property_info(o, 'foobar')
      end
    end
  end

  def test_that_property_info_fails_if_the_object_is_not_valid
    SCENARIOS.each do |args|
      run_test_as('programmer') do
        o = create(*args)
        recycle(o)
        assert_equal E_INVARG, property_info(o, 'foobar')
      end
    end
  end

  def test_that_property_info_fails_if_the_property_does_not_exist
    SCENARIOS.each do |args|
      run_test_as('programmer') do
        o = create(*args)
        assert_equal E_PROPNF, property_info(o, 'foobar')
      end
    end
  end

  def test_that_property_info_raises_an_error_if_the_property_is_built_in
    SCENARIOS.each do |args|
      run_test_as('programmer') do
        o = create(*args)
        assert_equal E_PROPNF, property_info(o, 'name')
      end
    end
  end

  def test_that_property_info_fails_if_the_programmer_does_not_have_read_permission
    PERMANENT_SCENARIOS.each do |args|
      o = nil
      run_test_as('programmer') do
        o = create(*args)
        add_property(o, 'foobar', 0, ['player', ''])
      end
      run_test_as('programmer') do
        assert_equal E_PERM, property_info(o, 'foobar')
      end
    end
  end

  def test_that_property_info_succeeds_if_the_programmer_has_read_permission
    PERMANENT_SCENARIOS.each do |args|
      o = nil
      run_test_as('programmer') do
        o = create(*args)
        add_property(o, 'foobar', 0, ['player', 'r'])
      end
      run_test_as('programmer') do
        assert_not_equal E_PERM, property_info(o, 'foobar')
      end
    end
  end

  def test_that_property_info_succeeds_if_the_programmer_is_a_wizard
    PERMANENT_SCENARIOS.each do |args|
      o = nil
      run_test_as('programmer') do
        o = create(*args)
        add_property(o, 'foobar', 0, ['player', ''])
      end
      run_test_as('wizard') do
        assert_not_equal E_PERM, property_info(o, 'foobar')
      end
    end
  end

  ## set_property_info

  def test_that_set_property_info_works_on_objects
    PERMANENT_SCENARIOS.each do |args|
      run_test_as('programmer') do
        o = create(*args)
        add_property(o, 'foobar', 0, [player, 'rw'])
        set_property_info(o, 'foobar', [player, 'c'])
        assert_equal [player, 'c'], property_info(o, 'foobar')
      end
    end
  end

  def test_that_set_property_info_fails_if_the_object_is_not_valid
    PERMANENT_SCENARIOS.each do |args|
      run_test_as('programmer') do
        o = create(*args)
        recycle(o)
        assert_equal E_INVARG, set_property_info(o, 'foobar', [player, ''])
      end
    end
  end

  def test_that_set_property_info_fails_if_the_property_does_not_exist
    PERMANENT_SCENARIOS.each do |args|
      run_test_as('programmer') do
        o = create(*args)
        assert_equal E_PROPNF, set_property_info(o, 'foobar', [player, ''])
      end
    end
  end

  def test_that_set_property_info_raises_an_error_if_the_property_is_built_in
    PERMANENT_SCENARIOS.each do |args|
      run_test_as('programmer') do
        o = create(*args)
        assert_equal E_PROPNF, set_property_info(o, 'name', [player, ''])
      end
    end
  end

  def test_that_set_property_info_fails_if_the_programmer_does_not_have_write_permission
    PERMANENT_SCENARIOS.each do |args|
      o = nil
      run_test_as('programmer') do
        o = create(*args)
        add_property(o, 'foobar', 0, ['player', ''])
      end
      run_test_as('programmer') do
        assert_equal E_PERM, set_property_info(o, 'foobar', [player, ''])
      end
    end
  end

  def test_that_set_property_info_fails_even_if_the_programmer_has_write_permission
    PERMANENT_SCENARIOS.each do |args|
      o = nil
      run_test_as('programmer') do
        o = create(*args)
        add_property(o, 'foobar', 0, ['player', 'w'])
      end
      run_test_as('programmer') do
        assert_equal E_PERM, set_property_info(o, 'foobar', [player, ''])
      end
    end
  end

  def test_that_set_property_info_succeeds_if_the_programmer_is_a_wizard
    PERMANENT_SCENARIOS.each do |args|
      o = nil
      run_test_as('programmer') do
        o = create(*args)
        add_property(o, 'foobar', 0, ['player', ''])
      end
      run_test_as('wizard') do
        assert_not_equal E_PERM, set_property_info(o, 'foobar', [player, ''])
      end
    end
  end

  ## properties

  def test_that_properties_works_on_objects
    PERMANENT_SCENARIOS.each do |args|
      run_test_as('programmer') do
        o = create(*args)
        assert_equal [], properties(o)
        add_property(o, 'foobar', 0, [player, 'rw'])
        assert_equal 'foobar', properties(o)
      end
    end
  end

  def test_that_properties_filters_local_names_in_enumeration_order
    run_test_as('wizard') do
      parent = create(:object)
      add_property(parent, 'Foo_parent_msg', 1, [player, 'r'])
      o = create(parent)
      names = %w[Foo_hit_msg foo_miss_MSG foo_hit_count bar_hit_msg other]
      names.each { |name| add_property(o, name, 1, [player, '']) }

      assert_equal names, properties(o, {})
      assert_equal names, properties(o, 'prefix' => '', 'suffix' => '', 'contains' => '')
      assert_equal names[0..1], properties(o, 'prefix' => 'foo', 'suffix' => '_msg')
      assert_equal names.values_at(0, 2, 3), properties(o, 'contains' => 'HIT')
      assert_equal names[0], properties(o, 'prefix' => 'foo', 'suffix' => '_msg', 'contains' => 'hi')
      assert_equal names[0], properties(o, 'prefix' => 'Foo', 'case_sensitive' => true)
      assert_equal [], properties(o, 'suffix' => 'longer_than_any_property_name')
      assert_equal [], properties(o, 'contains' => 'longer_than_any_property_name')
      assert_equal [], properties(o, 'exact' => ['Foo_parent_msg', 'name'])
      assert_equal [], properties(o, 'exact' => [])
      assert_equal names[0..2], properties(o, 'exact' => [], 'prefix' => 'foo')
      assert_equal names.values_at(0, 4), properties(o, 'exact' => ['other', 'FOO_hit_msg', 'OTHER'])
      assert_equal names[4], properties(o, 'exact' => ['other', 'OTHER'], 'case_sensitive' => 1)
      assert_equal [], properties(o, 'exact' => ['OTHER'], 'case_sensitive' => 1)
      assert_equal names, properties(o, 'exclude' => ['OTHER'], 'case_sensitive' => 1)
      assert_equal names.values_at(0, 1, 4), properties(o, 'prefix' => 'foo', 'suffix' => '_msg',
                                                      'exact' => ['other', 'Foo_hit_msg'])
    end
  end

  def test_that_exclusions_override_exact_matches_and_precede_the_limit
    run_test_as('programmer') do
      o = create(:object)
      names = %w[skip_one two_msg x_middle_y four five six seven]
      names.each { |name| add_property(o, name, 1, [player, '']) }
      opts = {'exclude_prefix' => 'SKIP', 'exclude_suffix' => '_msg',
              'exclude_contains' => 'middle', 'exclude' => ['FOUR'], 'exact' => names}
      assert_equal names[4..6], properties(o, opts)
      assert_equal names[4..5], properties(o, opts.merge('limit' => 2))
      assert_equal names[0], properties(o, opts.merge('case_sensitive' => true, 'limit' => 1))
      assert_equal [], properties(o, 'limit' => 0)
      assert_equal [], properties(o, opts.merge('limit' => 0))
      assert_equal names, properties(o, 'limit' => 100)
      assert_equal [], properties(o, 'exclude_contains' => '')
    end
  end

  def test_that_properties_validates_all_options_even_with_no_results
    run_test_as('programmer') do
      o = create(:object)
      assert_equal E_TYPE, properties(o, 'foo')
      assert_equal E_TYPE, properties(o, 1 => 'foo')
      assert_equal E_INVARG, properties(o, 'preifx' => 'foo')
      assert_equal E_INVARG, properties(o, 'inherited' => 1)
      assert_equal E_INVARG, properties(o, 'limit' => -1)
      assert_equal E_TYPE, properties(o, 'exact' => [], 'exclude' => ['foo', 1])
      %w[prefix suffix contains exclude_prefix exclude_suffix exclude_contains exact exclude limit case_sensitive].each do |key|
        assert_equal E_TYPE, properties(o, key => 1.5)
      end
      %w[exact exclude].each do |key|
        assert_equal E_TYPE, properties(o, key => ['foo', 1], 'limit' => 0)
      end
    end
  end

  def test_that_filtering_preserves_object_read_permissions
    SCENARIOS.each do |args|
      o = nil
      run_test_as('programmer') do
        o = create(*args)
        set(o, 'r', 0)
        assert_equal [], properties(o, 'prefix' => 'private')
      end
      run_test_as('programmer') do
        assert_equal E_PERM, properties(o, 'limit' => 0)
        assert_equal E_PERM, properties(o, 'exact' => [])
        assert_equal E_PERM, properties(o, 'prefix' => 'private')
      end
      run_test_as('wizard') do
        assert_equal [], properties(o, 'prefix' => 'private')
        recycle(o)
        assert_equal E_INVARG, properties(o, 'limit' => 0)
      end
    end
  end

  def test_that_filtering_public_objects_does_not_require_property_read_permission
    o = nil
    run_test_as('wizard') do
      o = create(:object)
      add_property(o, 'private_value', 123, [player, ''])
      set(o, 'r', 1)
    end
    run_test_as('programmer') do
      assert_equal E_PERM, property_info(o, 'private_value')
      assert_equal 'private_value', properties(o, 'prefix' => 'private')
      assert_equal E_PERM, property_info(o, 'private_value')
    end
  end

  def test_that_fuzzy_property_filters_agree_with_literal_string_matching
    run_test_as('programmer') do
      o = create(:object)
      with_mutating_binary_string('Prefix_Middle_Suffix') do |g|
        names = 20.times.map { |i| "#{i}_#{g.next}" }
        names.each { |name| add_property(o, name, 1, [player, '']) }
        40.times do
          needle = g.next[4, 6]
          expected = names.select { |name| name.downcase.include?(needle.downcase) }
          assert_equal expected, Array(properties(o, 'contains' => needle))
        end
      end
    end
  end

  def test_that_properties_fails_if_the_object_is_not_valid
    SCENARIOS.each do |args|
      run_test_as('programmer') do
        o = create(*args)
        recycle(o)
        assert_equal E_INVARG, properties(o)
      end
    end
  end

  def test_that_properties_fails_if_the_programmer_does_not_have_read_permission
    SCENARIOS.each do |args|
      o = nil
      run_test_as('programmer') do
        o = create(*args)
        set(o, 'r', 0)
      end
      run_test_as('programmer') do
        assert_equal E_PERM, properties(o)
      end
    end
  end

  def test_that_properties_succeeds_if_the_programmer_has_read_permission
    SCENARIOS.each do |args|
      o = nil
      run_test_as('programmer') do
        o = create(*args)
        set(o, 'r', 1)
      end
      run_test_as('programmer') do
        assert_not_equal E_PERM, properties(o)
      end
    end
  end

  def test_that_properties_succeeds_if_the_programmer_is_a_wizard
    SCENARIOS.each do |args|
      o = nil
      run_test_as('programmer') do
        o = create(*args)
        set(o, 'r', 0)
      end
      run_test_as('wizard') do
        assert_not_equal E_PERM, properties(o)
      end
    end
  end

  def test_that_properties_and_inheritance_work
    PERMANENT_SCENARIOS.each do |args|
      run_test_as('wizard') do
        e = create(NOTHING)
        b = create(NOTHING)
        c = create(NOTHING)

        add_property(e, 'e1', 'e1', [player, ''])
        add_property(e, 'e', 'e', [player, ''])
        add_property(b, 'b1', ['b1'], [player, 'r'])
        add_property(b, 'b', ['b'], [player, 'r'])
        add_property(c, 'c', location, [player, 'w'])

        m = create(e, args[1])
        n = create(e, args[1])

        assert_equal [player, ''], property_info(e, 'e')
        assert_equal [player, ''], property_info(e, 'e1')
        assert_equal E_PROPNF, property_info(e, 'b')
        assert_equal E_PROPNF, property_info(e, 'b1')
        assert_equal E_PROPNF, property_info(e, 'c')
        assert_equal [player, ''], property_info(m, 'e1')
        assert_equal [player, ''], property_info(m, 'e')
        assert_equal E_PROPNF, property_info(n, 'b1')
        assert_equal E_PROPNF, property_info(n, 'b')

        assert_equal 'e', get(e, 'e')
        assert_equal 'e1', get(e, 'e1')
        assert_equal E_PROPNF, get(e, 'b')
        assert_equal E_PROPNF, get(e, 'b1')
        assert_equal E_PROPNF, get(e, 'c')
        assert_equal 'e', get(m, 'e')
        assert_equal 'e1', get(m, 'e1')
        assert_equal 'e', get(n, 'e')
        assert_equal 'e1', get(n, 'e1')

        assert_equal 'ee', set(e, 'e', 'ee')
        assert_equal E_PROPNF, set(e, 'b', 'bb')
        assert_equal E_PROPNF, set(e, 'c', 'cc')
        assert_equal '11', set(m, 'e', '11')
        assert_equal 'ee', set(n, 'e', 'ee')

        assert_equal 'ee', get(e, 'e')
        assert_equal E_PROPNF, get(e, 'b')
        assert_equal E_PROPNF, get(e, 'c')
        assert_equal '11', get(m, 'e')
        assert_equal 'ee', get(n, 'e')

        assert_equal 'e', set(e, 'e', 'e')

        assert_equal 'e', get(e, 'e')
        assert_equal E_PROPNF, get(e, 'b')
        assert_equal E_PROPNF, get(e, 'c')
        assert_equal '11', get(m, 'e')
        assert_equal 'ee', get(n, 'e')

        clear_property(m, 'e')
        clear_property(n, 'e')

        chparent(e, b)

        assert_equal [player, ''], property_info(e, 'e')
        assert_equal [player, ''], property_info(e, 'e1')
        assert_equal [player, 'r'], property_info(e, 'b')
        assert_equal [player, 'r'], property_info(e, 'b1')
        assert_equal E_PROPNF, property_info(e, 'c')
        assert_equal [player, ''], property_info(m, 'e1')
        assert_equal [player, ''], property_info(m, 'e')
        assert_equal [player, 'r'], property_info(n, 'b1')
        assert_equal [player, 'r'], property_info(n, 'b')

        assert_equal 'e', get(e, 'e')
        assert_equal 'e1', get(e, 'e1')
        assert_equal 'b', get(e, 'b')
        assert_equal 'b1', get(e, 'b1')
        assert_equal E_PROPNF, get(e, 'c')
        assert_equal 'e', get(m, 'e')
        assert_equal 'e1', get(m, 'e1')
        assert_equal 'e', get(n, 'e')
        assert_equal 'e1', get(n, 'e1')

        chparent(e, c)

        assert_equal [player, ''], property_info(e, 'e')
        assert_equal [player, ''], property_info(e, 'e1')
        assert_equal E_PROPNF, property_info(e, 'b')
        assert_equal E_PROPNF, property_info(e, 'b1')
        assert_equal [player, 'w'], property_info(e, 'c')
        assert_equal [player, ''], property_info(m, 'e1')
        assert_equal [player, ''], property_info(m, 'e')
        assert_equal E_PROPNF, property_info(n, 'b1')
        assert_equal E_PROPNF, property_info(n, 'b')
        assert_equal [player, 'w'], property_info(m, 'c')
        assert_equal [player, 'w'], property_info(n, 'c')

        assert_equal 'e', get(e, 'e')
        assert_equal 'e1', get(e, 'e1')
        assert_equal E_PROPNF, get(e, 'b')
        assert_equal E_PROPNF, get(e, 'b1')
        assert_equal location, get(e, 'c')
        assert_equal 'e', get(m, 'e')
        assert_equal 'e1', get(m, 'e1')
        assert_equal 'e', get(n, 'e')
        assert_equal 'e1', get(n, 'e1')
        assert_equal location, get(m, 'c')
        assert_equal location, get(n, 'c')

        chparent(m, NOTHING)
        chparent(n, NOTHING)

        delete_property(c, 'c')
        add_property(c, 'c', 'c', [player, 'c'])

        chparent(m, e)
        chparent(n, e)

        assert_equal [player, ''], property_info(e, 'e')
        assert_equal [player, ''], property_info(e, 'e1')
        assert_equal E_PROPNF, property_info(e, 'b')
        assert_equal E_PROPNF, property_info(e, 'b1')
        assert_equal [player, 'c'], property_info(e, 'c')
        assert_equal [player, ''], property_info(m, 'e1')
        assert_equal [player, ''], property_info(m, 'e')
        assert_equal E_PROPNF, property_info(n, 'b1')
        assert_equal E_PROPNF, property_info(n, 'b')
        assert_equal [player, 'c'], property_info(m, 'c')
        assert_equal [player, 'c'], property_info(n, 'c')

        assert_equal 'e', get(e, 'e')
        assert_equal 'e1', get(e, 'e1')
        assert_equal E_PROPNF, get(e, 'b')
        assert_equal E_PROPNF, get(e, 'b1')
        assert_equal 'c', get(e, 'c')
        assert_equal 'e', get(m, 'e')
        assert_equal 'e1', get(m, 'e1')
        assert_equal 'e', get(n, 'e')
        assert_equal 'e1', get(n, 'e1')
        assert_equal 'c', get(m, 'c')
        assert_equal 'c', get(n, 'c')

        assert_equal E_PROPNF, delete_property(m, 'e')
        assert_equal E_PROPNF, delete_property(n, 'e')

        chparent(m, NOTHING)
        chparent(n, NOTHING)

        delete_property(c, 'c')

        chparent(m, e)
        chparent(n, e)

        assert_equal 'e', get(e, 'e')
        assert_equal E_PROPNF, get(e, 'b')
        assert_equal E_PROPNF, get(e, 'c')
        assert_equal 'e', get(m, 'e')
        assert_equal 'e', get(n, 'e')

        chparent(m, NOTHING)
        chparent(n, NOTHING)

        add_property(c, 'c', location, [player, 'w'])

        chparent(m, e)
        chparent(n, e)

        chparents(e, [b, c])

        assert_equal [player, ''], property_info(e, 'e')
        assert_equal [player, ''], property_info(e, 'e1')
        assert_equal [player, 'r'], property_info(e, 'b')
        assert_equal [player, 'r'], property_info(e, 'b1')
        assert_equal [player, 'w'], property_info(e, 'c')
        assert_equal [player, ''], property_info(m, 'e')
        assert_equal [player, ''], property_info(m, 'e1')
        assert_equal [player, 'r'], property_info(m, 'b')
        assert_equal [player, 'r'], property_info(m, 'b1')
        assert_equal [player, 'w'], property_info(m, 'c')
        assert_equal [player, ''], property_info(n, 'e')
        assert_equal [player, ''], property_info(n, 'e1')
        assert_equal [player, 'r'], property_info(n, 'b')
        assert_equal [player, 'r'], property_info(n, 'b1')
        assert_equal [player, 'w'], property_info(n, 'c')

        assert_equal 'e', get(e, 'e')
        assert_equal 'e1', get(e, 'e1')
        assert_equal 'b', get(e, 'b')
        assert_equal 'b1', get(e, 'b1')
        assert_equal location, get(e, 'c')
        assert_equal 'e', get(m, 'e')
        assert_equal 'e', get(n, 'e')
        assert_equal 'e1', get(m, 'e1')
        assert_equal 'e1', get(n, 'e1')
        assert_equal 'b', get(m, 'b')
        assert_equal 'b', get(n, 'b')
        assert_equal 'b1', get(m, 'b1')
        assert_equal 'b1', get(n, 'b1')
        assert_equal location, get(m, 'c')
        assert_equal location, get(n, 'c')

        assert_equal 'ee', set(e, 'e', 'ee')
        assert_equal 'bb', set(e, 'b', ['bb'])
        assert_equal location, set(e, 'c', location)
        assert_equal '11', set(m, 'e', '11')
        assert_equal 'ee', set(n, 'e', 'ee')
        assert_equal '22', set(m, 'b', ['22'])
        assert_equal 'bb', set(n, 'b',  ['bb'])
        assert_equal location, set(m, 'c', location)
        assert_equal location, set(n, 'c', location)

        assert_equal 'ee', get(e, 'e')
        assert_equal 'e1', get(e, 'e1')
        assert_equal 'bb', get(e, 'b')
        assert_equal 'b1', get(e, 'b1')
        assert_equal location, get(e, 'c')
        assert_equal '11', get(m, 'e')
        assert_equal 'ee', get(n, 'e')
        assert_equal 'e1', get(m, 'e1')
        assert_equal 'e1', get(n, 'e1')
        assert_equal '22', get(m, 'b')
        assert_equal 'bb', get(n, 'b')
        assert_equal 'b1', get(m, 'b1')
        assert_equal 'b1', get(n, 'b1')
        assert_equal location, get(m, 'c')
        assert_equal location, get(n, 'c')

        assert_equal 'e', set(e, 'e',  'e')

        assert_equal 'e', get(e, 'e')
        assert_equal 'e1', get(e, 'e1')
        assert_equal 'bb', get(e, 'b')
        assert_equal 'b1', get(e, 'b1')
        assert_equal location, get(e, 'c')
        assert_equal '11', get(m, 'e')
        assert_equal 'ee', get(n, 'e')
        assert_equal 'e1', get(m, 'e1')
        assert_equal 'e1', get(n, 'e1')
        assert_equal '22', get(m, 'b')
        assert_equal 'bb', get(n, 'b')
        assert_equal 'b1', get(m, 'b1')
        assert_equal 'b1', get(n, 'b1')
        assert_equal location, get(m, 'c')
        assert_equal location, get(n, 'c')

        clear_property(m, 'e')
        clear_property(n, 'e')
        clear_property(m, 'b')
        clear_property(n, 'b')

        assert_equal 'e', get(e, 'e')
        assert_equal 'e1', get(e, 'e1')
        assert_equal 'bb', get(e, 'b')
        assert_equal 'b1', get(e, 'b1')
        assert_equal location, get(e, 'c')
        assert_equal 'e', get(m, 'e')
        assert_equal 'e', get(n, 'e')
        assert_equal 'e1', get(m, 'e1')
        assert_equal 'e1', get(n, 'e1')
        assert_equal 'bb', get(m, 'b')
        assert_equal 'bb', get(n, 'b')
        assert_equal 'b1', get(m, 'b1')
        assert_equal 'b1', get(n, 'b1')
        assert_equal location, get(m, 'c')
        assert_equal location, get(n, 'c')

        assert_equal 'b', set(e, 'b',  ['b'])

        chparents(e, [c, b])

        assert_equal [player, ''], property_info(e, 'e')
        assert_equal [player, ''], property_info(e, 'e1')
        assert_equal [player, 'r'], property_info(e, 'b')
        assert_equal [player, 'r'], property_info(e, 'b1')
        assert_equal [player, 'w'], property_info(e, 'c')
        assert_equal [player, ''], property_info(m, 'e')
        assert_equal [player, ''], property_info(m, 'e1')
        assert_equal [player, 'r'], property_info(m, 'b')
        assert_equal [player, 'r'], property_info(m, 'b1')
        assert_equal [player, 'w'], property_info(m, 'c')
        assert_equal [player, ''], property_info(n, 'e')
        assert_equal [player, ''], property_info(n, 'e1')
        assert_equal [player, 'r'], property_info(n, 'b')
        assert_equal [player, 'r'], property_info(n, 'b1')
        assert_equal [player, 'w'], property_info(n, 'c')

        assert_equal 'e', get(e, 'e')
        assert_equal 'e1', get(e, 'e1')
        assert_equal 'b', get(e, 'b')
        assert_equal 'b1', get(e, 'b1')
        assert_equal location, get(e, 'c')
        assert_equal 'e', get(m, 'e')
        assert_equal 'e', get(n, 'e')
        assert_equal 'e1', get(m, 'e1')
        assert_equal 'e1', get(n, 'e1')
        assert_equal 'b', get(m, 'b')
        assert_equal 'b', get(n, 'b')
        assert_equal 'b1', get(m, 'b1')
        assert_equal 'b1', get(n, 'b1')
        assert_equal location, get(m, 'c')
        assert_equal location, get(n, 'c')

        assert_equal E_PROPNF, delete_property(m, 'e')
        assert_equal E_PROPNF, delete_property(n, 'e')

        chparent(m, NOTHING)
        chparent(n, NOTHING)

        delete_property(c, 'c')

        chparent(m, e)
        chparent(n, e)

        assert_equal 'e', get(e, 'e')
        assert_equal 'e1', get(e, 'e1')
        assert_equal 'b', get(e, 'b')
        assert_equal 'b1', get(e, 'b1')
        assert_equal E_PROPNF, get(e, 'c')
        assert_equal 'e', get(m, 'e')
        assert_equal 'e', get(n, 'e')
        assert_equal 'e1', get(m, 'e1')
        assert_equal 'e1', get(n, 'e1')
        assert_equal 'b', get(m, 'b')
        assert_equal 'b', get(n, 'b')
        assert_equal 'b1', get(m, 'b1')
        assert_equal 'b1', get(n, 'b1')
        assert_equal E_PROPNF, get(m, 'c')
        assert_equal E_PROPNF, get(n, 'c')

        r = create([])

        add_property(r, 'rrrr', 'rrrr', [player, ''])
        add_property(r, 'rrr', 'rrr', [player, 'r'])
        add_property(r, 'rr', 'rr', [player, 'w'])

         chparents(e, [b, r, c])

        assert_equal [player, ''], property_info(e, 'e')
        assert_equal [player, ''], property_info(e, 'e1')
        assert_equal [player, 'r'], property_info(e, 'b')
        assert_equal [player, 'r'], property_info(e, 'b1')
        assert_equal [player, 'w'], property_info(e, 'rr')
        assert_equal [player, 'r'], property_info(e, 'rrr')
        assert_equal [player, ''], property_info(e, 'rrrr')
        assert_equal E_PROPNF, property_info(e, 'c')
        assert_equal [player, ''], property_info(m, 'e')
        assert_equal [player, ''], property_info(m, 'e1')
        assert_equal [player, 'r'], property_info(m, 'b')
        assert_equal [player, 'r'], property_info(m, 'b1')
        assert_equal [player, 'w'], property_info(m, 'rr')
        assert_equal [player, 'r'], property_info(m, 'rrr')
        assert_equal [player, ''], property_info(m, 'rrrr')
        assert_equal E_PROPNF, property_info(m, 'c')
        assert_equal [player, ''], property_info(n, 'e')
        assert_equal [player, ''], property_info(n, 'e1')
        assert_equal [player, 'r'], property_info(n, 'b')
        assert_equal [player, 'r'], property_info(n, 'b1')
        assert_equal [player, 'w'], property_info(n, 'rr')
        assert_equal [player, 'r'], property_info(n, 'rrr')
        assert_equal [player, ''], property_info(n, 'rrrr')
        assert_equal E_PROPNF, property_info(n, 'c')

        assert_equal 'e', get(e, 'e')
        assert_equal 'e1', get(e, 'e1')
        assert_equal 'b', get(e, 'b')
        assert_equal 'b1', get(e, 'b1')
        assert_equal 'rr', get(e, 'rr')
        assert_equal 'rrr', get(e, 'rrr')
        assert_equal 'rrrr', get(e, 'rrrr')
        assert_equal E_PROPNF, get(e, 'c')
        assert_equal 'e', get(m, 'e')
        assert_equal 'e', get(n, 'e')
        assert_equal 'e1', get(m, 'e1')
        assert_equal 'e1', get(n, 'e1')
        assert_equal 'b', get(m, 'b')
        assert_equal 'b', get(n, 'b')
        assert_equal 'b1', get(m, 'b1')
        assert_equal 'b1', get(n, 'b1')
        assert_equal 'rr', get(m, 'rr')
        assert_equal 'rrr', get(m, 'rrr')
        assert_equal 'rrrr', get(m, 'rrrr')
        assert_equal 'rr', get(n, 'rr')
        assert_equal 'rrr', get(n, 'rrr')
        assert_equal 'rrrr', get(n, 'rrrr')
        assert_equal E_PROPNF, get(m, 'c')
        assert_equal E_PROPNF, get(n, 'c')

        chparent(m, NOTHING)
        chparent(n, NOTHING)

        delete_property(r, 'rrr')

        chparent(m, e)
        chparent(n, e)

        assert_equal [player, ''], property_info(e, 'e')
        assert_equal [player, ''], property_info(e, 'e1')
        assert_equal [player, 'r'], property_info(e, 'b')
        assert_equal [player, 'r'], property_info(e, 'b1')
        assert_equal [player, 'w'], property_info(e, 'rr')
        assert_equal E_PROPNF, property_info(e, 'rrr')
        assert_equal [player, ''], property_info(e, 'rrrr')
        assert_equal E_PROPNF, property_info(e, 'c')
        assert_equal [player, ''], property_info(m, 'e')
        assert_equal [player, ''], property_info(m, 'e1')
        assert_equal [player, 'r'], property_info(m, 'b')
        assert_equal [player, 'r'], property_info(m, 'b1')
        assert_equal [player, 'w'], property_info(m, 'rr')
        assert_equal E_PROPNF, property_info(m, 'rrr')
        assert_equal [player, ''], property_info(m, 'rrrr')
        assert_equal E_PROPNF, property_info(m, 'c')
        assert_equal [player, ''], property_info(n, 'e')
        assert_equal [player, ''], property_info(n, 'e1')
        assert_equal [player, 'r'], property_info(n, 'b')
        assert_equal [player, 'r'], property_info(n, 'b1')
        assert_equal [player, 'w'], property_info(n, 'rr')
        assert_equal E_PROPNF, property_info(n, 'rrr')
        assert_equal [player, ''], property_info(n, 'rrrr')
        assert_equal E_PROPNF, property_info(n, 'c')

        assert_equal 'e', get(e, 'e')
        assert_equal 'e1', get(e, 'e1')
        assert_equal 'b', get(e, 'b')
        assert_equal 'b1', get(e, 'b1')
        assert_equal 'rr', get(e, 'rr')
        assert_equal E_PROPNF, get(e, 'rrr')
        assert_equal 'rrrr', get(e, 'rrrr')
        assert_equal E_PROPNF, get(e, 'c')
        assert_equal 'e', get(m, 'e')
        assert_equal 'e', get(n, 'e')
        assert_equal 'e1', get(m, 'e1')
        assert_equal 'e1', get(n, 'e1')
        assert_equal 'b', get(m, 'b')
        assert_equal 'b', get(n, 'b')
        assert_equal 'b1', get(m, 'b1')
        assert_equal 'b1', get(n, 'b1')
        assert_equal 'rr', get(m, 'rr')
        assert_equal E_PROPNF, get(m, 'rrr')
        assert_equal 'rrrr', get(m, 'rrrr')
        assert_equal 'rr', get(n, 'rr')
        assert_equal E_PROPNF, get(n, 'rrr')
        assert_equal 'rrrr', get(n, 'rrrr')
        assert_equal E_PROPNF, get(m, 'c')
        assert_equal E_PROPNF, get(n, 'c')

        chparents(e, [c, b])

        assert_equal [player, ''], property_info(e, 'e')
        assert_equal [player, ''], property_info(e, 'e1')
        assert_equal [player, 'r'], property_info(e, 'b')
        assert_equal [player, 'r'], property_info(e, 'b1')
        assert_equal E_PROPNF, property_info(e, 'rr')
        assert_equal E_PROPNF, property_info(e, 'rrr')
        assert_equal E_PROPNF, property_info(e, 'rrrr')
        assert_equal E_PROPNF, property_info(e, 'c')
        assert_equal [player, ''], property_info(m, 'e')
        assert_equal [player, ''], property_info(m, 'e1')
        assert_equal [player, 'r'], property_info(m, 'b')
        assert_equal [player, 'r'], property_info(m, 'b1')
        assert_equal E_PROPNF, property_info(m, 'rr')
        assert_equal E_PROPNF, property_info(m, 'rrr')
        assert_equal E_PROPNF, property_info(m, 'rrrr')
        assert_equal E_PROPNF, property_info(m, 'c')
        assert_equal [player, ''], property_info(n, 'e')
        assert_equal [player, ''], property_info(n, 'e1')
        assert_equal [player, 'r'], property_info(n, 'b')
        assert_equal [player, 'r'], property_info(n, 'b1')
        assert_equal E_PROPNF, property_info(n, 'rr')
        assert_equal E_PROPNF, property_info(n, 'rrr')
        assert_equal E_PROPNF, property_info(n, 'rrrr')
        assert_equal E_PROPNF, property_info(n, 'c')

        assert_equal 'e', get(e, 'e')
        assert_equal 'e1', get(e, 'e1')
        assert_equal 'b', get(e, 'b')
        assert_equal 'b1', get(e, 'b1')
        assert_equal E_PROPNF, get(e, 'rr')
        assert_equal E_PROPNF, get(e, 'rrr')
        assert_equal E_PROPNF, get(e, 'rrrr')
        assert_equal E_PROPNF, get(e, 'c')
        assert_equal 'e', get(m, 'e')
        assert_equal 'e', get(n, 'e')
        assert_equal 'e1', get(m, 'e1')
        assert_equal 'e1', get(n, 'e1')
        assert_equal 'b', get(m, 'b')
        assert_equal 'b', get(n, 'b')
        assert_equal 'b1', get(m, 'b1')
        assert_equal 'b1', get(n, 'b1')
        assert_equal E_PROPNF, get(m, 'rr')
        assert_equal E_PROPNF, get(m, 'rrr')
        assert_equal E_PROPNF, get(m, 'rrrr')
        assert_equal E_PROPNF, get(n, 'rr')
        assert_equal E_PROPNF, get(n, 'rrr')
        assert_equal E_PROPNF, get(n, 'rrrr')
        assert_equal E_PROPNF, get(m, 'c')
        assert_equal E_PROPNF, get(n, 'c')
      end
    end
  end

  def test_that_adding_and_deleting_properties_works_with_multiple_inheritance
    SCENARIOS.each do |args|
      run_test_as('programmer') do
        a = create(NOTHING)
        add_property(a, 'x', 1, [player, ''])
        add_property(a, 'y', 2, [player, ''])
        add_property(a, 'z', 3, [player, ''])

        b = create(a)
        add_property(b, 'm', 4, [player, ''])
        add_property(b, 'n', 5, [player, ''])

        c = create(b)
        add_property(c, 'c', 6, [player, ''])

        d = create([a, c], args[1])

        assert_equal 1, get(d, 'x')
        assert_equal 2, get(d, 'y')
        assert_equal 3, get(d, 'z')
        assert_equal 4, get(d, 'm')
        assert_equal 5, get(d, 'n')
        assert_equal 6, get(d, 'c')

        assert_equal 1, get(c, 'x')
        assert_equal 2, get(c, 'y')
        assert_equal 3, get(c, 'z')
        assert_equal 4, get(c, 'm')
        assert_equal 5, get(c, 'n')
        assert_equal 6, get(c, 'c')

        chparent(d, NOTHING)

        delete_property(a, 'y')

        chparents(d, [a, c])

        assert_equal 1, get(d, 'x')
        assert_equal E_PROPNF, get(d, 'y')
        assert_equal 3, get(d, 'z')
        assert_equal 4, get(d, 'm')
        assert_equal 5, get(d, 'n')
        assert_equal 6, get(d, 'c')

        assert_equal 1, get(c, 'x')
        assert_equal E_PROPNF, get(c, 'y')
        assert_equal 3, get(c, 'z')
        assert_equal 4, get(c, 'm')
        assert_equal 5, get(c, 'n')
        assert_equal 6, get(c, 'c')

        chparent(d, NOTHING)

        delete_property(b, 'm')

        chparents(d, [a, c])

        assert_equal 1, get(d, 'x')
        assert_equal E_PROPNF, get(d, 'y')
        assert_equal 3, get(d, 'z')
        assert_equal E_PROPNF, get(d, 'm')
        assert_equal 5, get(d, 'n')
        assert_equal 6, get(d, 'c')

        assert_equal 1, get(c, 'x')
        assert_equal E_PROPNF, get(c, 'y')
        assert_equal 3, get(c, 'z')
        assert_equal E_PROPNF, get(c, 'm')
        assert_equal 5, get(c, 'n')
        assert_equal 6, get(c, 'c')

        chparent(d, NOTHING)

        add_property(a, 's', 7, [player, ''])

        chparents(d, [a, c])

        assert_equal 1, get(d, 'x')
        assert_equal 3, get(d, 'z')
        assert_equal 5, get(d, 'n')
        assert_equal 6, get(d, 'c')
        assert_equal 7, get(d, 's')

        assert_equal 1, get(c, 'x')
        assert_equal 3, get(c, 'z')
        assert_equal 5, get(c, 'n')
        assert_equal 6, get(c, 'c')
        assert_equal 7, get(c, 's')

        chparent(d, NOTHING)

        add_property(b, 't', 8, [player, ''])

        chparents(d, [a, c])

        assert_equal 1, get(d, 'x')
        assert_equal 3, get(d, 'z')
        assert_equal 5, get(d, 'n')
        assert_equal 6, get(d, 'c')
        assert_equal 7, get(d, 's')
        assert_equal 8, get(d, 't')

        assert_equal 1, get(c, 'x')
        assert_equal 3, get(c, 'z')
        assert_equal 5, get(c, 'n')
        assert_equal 6, get(c, 'c')
        assert_equal 7, get(c, 's')
        assert_equal 8, get(c, 't')
      end
    end
  end

end
