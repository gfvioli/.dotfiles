# config.nu
#
# Installed by:
# version = "0.101.0"
#
# This file is used to override default Nushell settings, define
# (or import) custom commands, or run any other startup tasks.
# See https://www.nushell.sh/book/configuration.html
#
# This file is loaded after env.nu and before login.nu
#
# You can open this file in your default editor using:
# config nu
#
# See `help config nu` for more options
#
# You can remove these comments if you want or leave
# them for future reference.
$env.config = {
    shell_integration: {
        osc133: false,
    }
    edit_mode: vi
}
source ~/.zoxide.nu
use ~/.cache/starship/init.nu
source ~/.cache/carapace/init.nu

# tokyonight night colours (nushell/nu_scripts themes/nu-themes/tokyo-night.nu)
use ~/.config/nushell/tokyo-night.nu
$env.config.color_config = (tokyo-night)
