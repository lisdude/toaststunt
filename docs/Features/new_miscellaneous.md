- Miscellaneous changes:
    - .last_move (a map of an object's last location and the time() it moved)
    - Sub-second fork and suspend
    - Call 'do_blank_command' on listening objects when a blank command is issued
    - Allow `"string" in "some other string"` as a shortcut for index()
    - Allow exec to set environment variables with a new argument
    - Change the server log message when calling switch_player()
    - Deprecation of `tonum()` in favor of `toint()`
    - Move #0.dump_interval to $server_options.dump_interval
    - New argument to `notify()` to suppress the newline
    - Support object lists in `isa()` as well as an optional third argument to return the matching parent rather than simply true or false
    - New argument to `move()` to effectively `listinsert()` the object into the destination's .contents
    - New argument to `is_member()` for controlling case sensitivity of equality comparisons. No third argument or a true value results in standard functionality; a false value as the third argument results in case not mattering at all
    - Update `random()` to accept a second optional argument for setting the maximum value returned. Including the second argument will treat the first argument as the minimum.
    - Update `shutdown()` to accept a second optional argument for triggering an unclean shutdown (panic). This effectively replaces the `panic()` builtin, previously available in versions 2.7.3 and earlier.
    - SIGUSR1 will close and reopen the logfile, allowing it to be rotated without restarting the server.
    - '-m' command line option to clear all last_move properties in your database (and not set them again for the lifetime of the process).
    - Build system is now CMake
    - Boolean (BOOL) type
    - Allow handling of SIGUSR signals in the database with `#0:handle_signal()`
    - Optional name filters and result limit for [`properties()`](#filtering-property-names)

### Filtering property names

`properties(object [, options])` returns the names defined directly on the
object in their usual order and spelling. Omitting the options map or passing
`[]` returns the full list. As with the one-argument call, the programmer must
have read access to the object, even for a zero limit. Filters inspect names
only. They do not read property values, check individual property permissions,
or include inherited names.

| Option | Type | Effect |
| --- | --- | --- |
| `prefix` | STR | Match the start of a name |
| `suffix` | STR | Match the end of a name |
| `contains` | STR | Match anywhere in a name |
| `exact` | LIST of STR | Include any of these whole names |
| `exclude_prefix` | STR | Omit names starting with this string |
| `exclude_suffix` | STR | Omit names ending with this string |
| `exclude_contains` | STR | Omit names containing this string |
| `exclude` | LIST of STR | Omit these whole names |
| `case_sensitive` | INT or BOOL | Use case-sensitive name comparisons when true |
| `limit` | INT | Stop after this many results, unlimited by default |

All comparisons are literal and case-insensitive by default. An empty prefix,
suffix, or substring matches every name. Option keys are case-insensitive.

A name must satisfy **all** supplied `prefix`, `suffix`, and `contains` tests,
**or** appear in `exact`. With only `exact` as an inclusion filter, only listed
names qualify, so `["exact" -> {}]` returns `{}`. Without any inclusion filters,
all names qualify. Any exclusion wins, even for an exact match. Each name
appears at most once. The limit applies after exclusions.

For example, if `properties(o)` returns
`{"hit_msg", "miss_msg", "Hit_Count", "title"}`:

```moo
properties(o, ["suffix" -> "_msg", "exact" -> {"title", "hit_msg"}])
    => {"hit_msg", "miss_msg", "title"}
properties(o, ["prefix" -> "hit", "exclude_suffix" -> "_msg", "limit" -> 1])
    => {"Hit_Count"}
properties(o, ["prefix" -> "hit", "case_sensitive" -> true])
    => {"hit_msg"}
```

Invalid option types, non-string keys, and non-string list members raise
`E_TYPE`. Unknown options and negative limits raise `E_INVARG`.
