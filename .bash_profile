#
# ~/.bash_profile
#

#XDG_DIRS
export XDG_CONFIG_HOME="$HOME/.config"
export XDG_DATA_HOME="$HOME/.local/share"
export XDG_STATE_HOME="$HOME/.local/state"
export XDG_CACHE_HOME="$HOME/.cache"

#Scripts directory
export PATH="$PATH:$HOME/.local/bin"

#History
export HISTSIZE=1000
export HISTFILE="${XDG_STATE_HOME}"/bash/history
export HISTFILESIZE=$HISTSIZE
export HISTCONTROL=ignoredups:erasedups:ignorespace
shopt -s histappend

#Other .directories
export CUDA_CACHE_PATH="${XDG_CACHE_HOME:-$HOME/.cache}"/nv
export GTK2_RC_FILES="$XDG_CONFIG_HOME/gtk-2.0/gtkrc":"$XDG_CONFIG_HOME/gtk-2.0/gtkrc.mine"
export NPM_CONFIG_USERCONFIG=$XDG_CONFIG_HOME/npm/npmrc
export PULSE_COOKIE="$XDG_CONFIG_HOME/pulse/cookie"
export GIT_CONFIG_GLOBAL="$XDG_CONFIG_HOME/git/config"
