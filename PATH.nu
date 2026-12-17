# Shared PATH policy. Machine-specific directories come from env.local.nu.

let python_env = ($env.VIRTUAL_ENV? | default -e $env.CONDA_PREFIX?)
let python_bins = if ($python_env | is-empty) {
  []
} else if $nu.os-info.family != "windows" {
  [($python_env | path join "bin")]
} else if ($env.VIRTUAL_ENV? | is-not-empty) {
  [($python_env | path join "Scripts")]
} else {
  # Windows Conda environments keep python.exe at their root.
  [$python_env]
}

let user_bins = [
  ($nu.home-dir | path join ".local" "bin")
  ($nu.home-dir | path join "node_modules")
  ($nu.home-dir | path join ".dotnet" "tools")
]
let preferred = ($python_bins | append ($env.NUSHELL_LOCAL_PATH_PREPEND? | default []))
let additional = ($env.NUSHELL_LOCAL_PATH_APPEND? | default [] | append $user_bins)
$env.PATH = (
  $env.PATH?
  | default []
  | prepend ($preferred | where {|dir| $dir | path exists})
  | append ($additional | where {|dir| $dir | path exists})
  | uniq
)

# Append login-shell additions without letting them override Nushell's PATH.
def import-login-shell-path [shell: string] {
  let executable = (which $"^($shell)" | get -o 0.path)
  if $executable == null { return [] }

  # Frame PATH so output from shell startup files cannot become a PATH entry.
  let command = if $nu.os-info.family == "windows" {
    # MSYS2/Cygwin shells must convert their Unix PATH to a native Windows list.
    r#'native_path=$(cygpath -wp "$PATH") || exit 1; printf '\036%s\036' "$native_path"'#
  } else {
    r#'printf '\036%s\036' "$PATH"'#
  }

  try {
    let result = (run-external $executable "-lic" $command | complete)
    let fields = ($result.stdout | split row (char --unicode 001e))
    if $result.exit_code == 0 and ($fields | length) == 3 {
      $fields.1 | split row (char esep) | where {|dir| $dir != ""}
    } else {
      []
    }
  } catch {
    []
  }
}

for shell in [zsh bash] {
  $env.PATH = ($env.PATH | append (import-login-shell-path $shell) | uniq)
}
