function pkgsync --description 'sync .config/packages lists with installed packages, show drift'
    set -l dir $HOME/.config/packages
    pacman -Qqen >$dir/repo.txt
    # local.txt (untracked) names packages the AUR cannot install
    touch $dir/local.txt
    pacman -Qqem | grep -vxFf $dir/local.txt >$dir/aur.txt
    dots --no-pager diff --stat -- .config/packages
    dots --no-pager diff -- .config/packages
end
