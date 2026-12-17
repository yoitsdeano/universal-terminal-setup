# Prerequisites: Nushell, Starship, Carapace, Fastfetch and Tailscale.

# Optional settings specific to this machine.
const local_library_developer_directory = ""
const local_env_file = path self "env.local.nu"
source (if ($local_env_file | path type) == "file" { $local_env_file } else { null })

# Shared executable search paths and tool locations.
source ./PATH.nu

# Private files are optional on a fresh checkout.
const secrets_file = path self "Secrets.nu"
source (if ($secrets_file | path type) == "file" { $secrets_file } else { null })
const local_secrets_file = path self "Secrets.local.nu"
source (if ($local_secrets_file | path type) == "file" { $local_secrets_file } else { null })

# ---

# General system variables.

$env.LANG = "en_AU.UTF-8"

# Custom directory for user executables.
$env.XDG_BIN_HOME = $"($env.HOME)/Library/Containers"

# ---

# Homebrew policy. Machine-specific paths are set in env.local.nu.
if (which ^brew | is-not-empty) {
  if ($env.KEY_FOR_GITHUB_TO_HOMEBREW? | is-not-empty) {
    $env.HOMEBREW_GITHUB_API_TOKEN = $env.KEY_FOR_GITHUB_TO_HOMEBREW
  }
  $env.HOMEBREW_CLEANUP_PERIODIC_FULL_DAYS = 2
  $env.HOMEBREW_GITHUB_PACKAGES_USER = "yoitsdeano"
  $env.HOMEBREW_NO_ASK = true
  $env.HOMEBREW_NO_ENV_HINTS = true
  $env.HOMEBREW_NO_INSECURE_REDIRECT = true
  $env.HOMEBREW_NO_UPDATE_REPORT_NEW = true
  $env.HOMEBREW_VERIFY_ATTESTATIONS = true
}

# Recreate Carapace's generated integration if cache cleanup removed it.
# env.nu runs before config.nu, which sources this file.
let carapace_init = ($nu.cache-dir | path join "carapace.nu")
if not ($carapace_init | path exists) {
  mkdir $nu.cache-dir
  carapace _carapace nushell | save --force $carapace_init
}
# Carapace: allow bridged completions from Homebrew-linked shell completions
$env.ENV_CONVERSIONS = (
  $env.ENV_CONVERSIONS
  | upsert CARAPACE_BRIDGES {
    from_string: {|s| $s | split row ","}
    to_string: {|v| $v | str join ","}
  }
)
$env.CARAPACE_BRIDGES = [
  zsh
  fish
  bash
  inshellisense
  carapace
  clap
  yargs
]

# Run Fastfetch at interactive startup; its local precache is optional.
def fastfetch [] {
  clear
  ^fastfetch

  let precache = ($env.FASTFETCH_PRECACHE_SCRIPT? | default "")
  if $precache != "" and ($precache | path exists) and (which ^python3 | is-not-empty) {
    job spawn { ^python3 $precache }
  }
}
if $nu.is-interactive {
  fastfetch
}

# Build the Starship integration locally before config.nu parses its source directive.
const starship_init_dir = if $local_library_developer_directory == "" {
  $nu.cache-dir | path join "Starship"
} else {
  $local_library_developer_directory | path join "Starship"
}
const starship_init_file = ($starship_init_dir | path join "Starship.nu")
mkdir $starship_init_dir
^starship init nu | save --force $starship_init_file

# Publish a loader that config.nu can parse without env.nu's variables.
let starship_loader = ($nu.cache-dir | path join "starship-loader.nu")
[
  $"const starship_target = ($starship_init_file | to nuon)"
  'source (if ($starship_target | path type) == "file" { $starship_target } else { null })'
] | str join (char newline) | save --force $starship_loader

# Manuals/man pages
$env.MANCOLOR = true

# Mole is optional. Use its canonical command name, not the short `mo` alias.
if (which ^mole | is-not-empty) {
  $env.MOLE_ENABLE_DISK_VERIFY = 1
}
