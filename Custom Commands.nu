def "big-broom" [] {
  if $nu.os-info.name != "macos" {
    error make {msg: "big-broom requires macOS."}
  }

  let missing = ([mo hermes brew] | where {|tool| which $"^($tool)" | is-empty})
  if ($missing | is-not-empty) {
    error make {msg: $"big-broom requires these commands on PATH: ($missing | str join ', ')."}
  }

  ^mo optimise
  ^hermes gateway stop
  ^brew upgrade
  ^hermes update
  ^hermes gateway stop
  ^hermes gateway start
}

def "ssh with local config" [setting: string, destination: string] {
  let config = ($env | get -o $setting)
  if ($config | is-empty) {
    error make {msg: $"Set ($setting) in env.local.nu to the SSH config on this device."}
  }
  if not ($config | path exists) {
    error make {msg: $"SSH config not found: ($config)"}
  }
  if (which ^ssh | is-empty) {
    error make {msg: "SSH is not on PATH."}
  }
  ^ssh -F $config $destination
}

def "restart" [program: string@[nushell]] {
  match $program {
    "nushell" => { exec nu }
  }
}

def "remote-connect" [destination: string@[ds, notebook-delta, notebook-kyber, deanos-server-factory]] {
  match $destination {
    "ds" => {
      ssh with local config "DS_SSH_CONFIG" ds
    },
    "deanos-server-factory" => {
      ssh with local config "DEANOS_FACTORY_SSH_CONFIG" deanos-factory-x86-64
    },
    "notebook-delta" => {
      tailscale ssh notebook-delta.taile93086.ts.net
    },
    "notebook-kyber" => {
      tailscale ssh deannet-notebook-kyber
    },
    _ => {
      error make {msg: $"Unknown remote-connect destination: ($destination)."}
    }
  }
}

module app-launcher {
  # Look inside ordinary subfolders, but never inside an app bundle.
  def "application bundles in" [folder: string] {
    let entries = (try { ls --full-paths $folder } catch { [] })

    $entries | each {|entry|
      let path = $entry.name
      if ($path | str lowercase | str ends-with ".app") {
        let target_type = if $entry.type == "symlink" {
          try { $path | path expand --strict | path type } catch { null }
        } else {
          $entry.type
        }
        if $target_type == "dir" {
          [{name: ($path | path parse | get stem), path: $path}]
        } else {
          []
        }
      } else if $entry.type == "dir" {
        application bundles in $path
      } else {
        []
      }
    } | flatten
  }

  def "application bundles" [] {
    if $nu.os-info.name != "macos" { return [] }

    # /Applications and /System/Applications are both shown in Finder's Applications.
    [
      ($env.HOME | path join "Applications")
      "/Applications"
      "/System/Applications"
    ]
    | append ($env.MACOS_EXTRA_APPLICATION_ROOTS? | default [])
    | each {|folder| application bundles in $folder }
    | flatten
  }

  def "complete application" [] {
    application bundles
    | group-by {|app| $app.name | str lowercase }
    | values
    | each {|apps|
      if ($apps | length) == 1 {
        let app = ($apps | first)
        let value = if $app.name =~ '^[A-Za-z_][A-Za-z0-9_-]*$' {
          $app.name
        } else {
          $app.name | to nuon
        }
        [{value: $value, description: $app.path}]
      } else {
        # Offer each full path when a name belongs to more than one app.
        $apps | each {|app|
          {value: ($app.path | to nuon), description: $app.name}
        }
      }
    }
    | flatten
  }

  # Launch a macOS app by name or by a path from the Applications folders.
  export def open-app [app: string@"complete application"] {
    if $nu.os-info.name != "macos" {
      error make {msg: "open-app launches macOS application bundles and requires macOS."}
    }
    let name = ($app | str lowercase)
    let matches = (application bundles | where {|bundle|
      $bundle.path == $app or ($bundle.name | str lowercase) == $name
    })

    match ($matches | length) {
      0 => { error make {msg: $"No application named '($app)' was found in your Applications folders."} }
      1 => { ^/usr/bin/open -a ($matches | first | get path) }
      _ => {
        let paths = ($matches | get path | str join "\n  ")
        error make {msg: $"More than one application is named '($app)'. Use Tab to select a full path:\n  ($paths)"}
      }
    }
  }
}

use app-launcher open-app
