# ~/.zshenv: read by EVERY zsh (interactive or not). Environment only.
# The actual variables/PATH live in ~/.profile so bash and zsh share them.
[[ -r "$HOME/.profile" ]] && emulate sh -c '. "$HOME/.profile"'

# Skip Ubuntu's /etc/zsh/zshrc compinit; oh-my-zsh runs its own (dump in ~/.cache/zsh)
skip_global_compinit=1
