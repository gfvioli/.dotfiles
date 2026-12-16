# Installing pyenv
. "$HOME/.cargo/env"

. "$HOME/.local/bin/env"

# >>> juliaup initialize >>>

# !! Contents within this block are managed by juliaup !!

case ":$PATH:" in
*:/home/gfvioli/.juliaup/bin:*) ;;

*)
    export PATH=/home/gfvioli/.juliaup/bin${PATH:+:${PATH}}
    ;;
esac

# <<< juliaup initialize <<<
