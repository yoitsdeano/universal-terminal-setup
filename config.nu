# Repair trailing separators in an inherited working directory without changing roots.
let inherited_pwd = ($env.PWD? | default "")
let normalised_pwd = ($inherited_pwd | path split | path join)
if $normalised_pwd != $inherited_pwd and ($inherited_pwd | path dirname) != $inherited_pwd {
  cd $normalised_pwd
}

$env.config.auto_cd_implicit = true

$env.config.completions.algorithm = "fuzzy"
$env.config.completions.partial = true
$env.config.completions.quick = true

$env.config.history.file_format = "sqlite"
$env.config.history.ignore_space_prefixed = false
$env.config.history.isolation = true
$env.config.history.max_size = 1000000
$env.config.history.path = $"($nu.cache-dir)/History"

# Homebrew command-not-found support for Nushell
#
# Homebrew officially provides command-not-found handlers for Bash, Zsh, and Fish.
# Nushell uses its own command_not_found hook, so this calls Homebrew's lookup
# command directly.
if (which ^brew | is-not-empty) {
  $env.config.hooks.command_not_found = {|command_name|
    try {
      let suggestion = (^brew which-formula --explain $command_name | complete)

      if $suggestion.exit_code == 0 and not ($suggestion.stdout | str trim | is-empty) {
        $suggestion.stdout | str trim
      } else {
        null
      }
    } catch {
      null
    }
  }
}

$env.config.rm.always_trash = true

$env.config.show_banner = false

$env.PROMPT_MULTILINE_INDICATOR = "↪  "
# $env.PROMPT_COMMAND_RIGHT = {||}

const carapace_init = ($nu.cache-dir | path join "carapace.nu")
source (if ($carapace_init | path type) == "file" { $carapace_init } else { null })

carapace --style 'carapace.Value=italic,red'
carapace --style 'carapace.Description=italic,blue'

# Use the generated loader without relying on env.nu's parser scope.
const starship_loader = ($nu.cache-dir | path join "starship-loader.nu")
source (if ($starship_loader | path type) == "file" { $starship_loader } else { null })

# Loading in my custom commands
source "./Custom Commands.nu"

# Loading in my custom aliases
source ./Aliases.nu
