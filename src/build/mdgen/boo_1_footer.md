# FILES

_\$XDG_CONFIG_HOME/boo/config.boo_

: Location of the default configuration file.

_\$HOME/Library/Application Support/ca.aliz.boo/config.boo_

: **On macOS**, location of the default configuration file. This location takes
precedence over the XDG environment locations.

_\$LOCALAPPDATA/boo/config.boo_

: **On Windows**, if _\$XDG_CONFIG_HOME_ is not set, _\$LOCALAPPDATA_ will be searched
for configuration files.

# ENVIRONMENT

**TERM**

: Defaults to `xterm-boo`. Can be configured with the `term` configuration option.

**BOO_RESOURCES_DIR**

: Where the Boo resources can be found.

**XDG_CONFIG_HOME**

: Default location for configuration files.

**$HOME/Library/Application Support/ca.aliz.boo**

: **MACOS ONLY** default location for configuration files. This location takes
precedence over the XDG environment locations.

**LOCALAPPDATA**

: **WINDOWS ONLY:** alternate location to search for configuration files.

**BOO_LOG**

: The `BOO_LOG` environment variable can be used to control which
destinations receive logs. Boo currently defines two destinations:

: - `stderr` - logging to `stderr`.
: - `macos` - logging to macOS's unified log (has no effect on non-macOS platforms).

: Combine values with a comma to enable multiple destinations. Prefix a
destination with `no-` to disable it. Enabling and disabling destinations
can be done at the same time. Setting `BOO_LOG` to `true` will enable all
destinations. Setting `BOO_LOG` to `false` will disable all destinations.

# BUGS

See GitHub issues: <https://github.com/ghostty-org/ghostty/issues>

# AUTHOR

Mitchell Hashimoto <m@mitchellh.com>
Boo contributors <https://github.com/ghostty-org/ghostty/graphs/contributors>

# SEE ALSO

**boo(5)**
