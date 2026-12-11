alias clipboard-restart='killall pboard'

if test -f ~/.config/fish/private.fish
    source ~/.config/fish/private.fish
end

fish_add_path /Users/jpollard/go/bin
fish_add_path /opt/homebrew/bin
fish_add_path /opt/bin
fish_add_path /usr/local/bin
fish_add_path ~/.rbenv/shims/
fish_add_path --append --path ~/Code/Strava/configuration/mesos/tools/
fish_add_path  /Users/jpollard/.sdkman/candidates/sbt/current/bin

uv generate-shell-completion fish | source

set -x GOPRIVATE 'github.com/strava/*'
set -x GOTESTSUM_FORMAT_ICONS 'hivis'
