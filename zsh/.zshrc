# Modular Zsh Configuration
# Dynamically source all .zsh files directly in the ~/.zsh_modules directory

ZSH_MODULES_DIR="$HOME/.zsh_modules"

if [[ -d "$ZSH_MODULES_DIR" ]]; then
  # The (N) prevents errors if no files are found
  for config_file in "$ZSH_MODULES_DIR"/*.zsh(N); do
    source "$config_file"
  done
fi

# Go-installed command-line tools
case ":$PATH:" in
  *":$HOME/go/bin:"*) ;;
  *) export PATH="$HOME/go/bin:$PATH" ;;
esac

# Start tmux only after every module and PATH update has been loaded.
if (( $+functions[_zsh_auto_tmux_startup] )); then
  _zsh_auto_tmux_startup
fi
