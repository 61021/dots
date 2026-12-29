function claude --wraps claude --description 'Claude Code: work account inside ~/stuff/code/iscqi, personal elsewhere'
    if not set -q CLAUDE_CONFIG_DIR; and string match -q -- "$HOME/stuff/code/iscqi/*" (pwd -P)/
        set -lx CLAUDE_CONFIG_DIR $HOME/.claude-work
        # skills/synced belongs to each account, so skills are linked one by one
        for link in (find $CLAUDE_CONFIG_DIR/skills -maxdepth 1 -xtype l)
            command rm -- $link
        end
        for skill in $HOME/.claude/skills/*
            set -l name (path basename $skill)
            test $name = synced; or test -e $CLAUDE_CONFIG_DIR/skills/$name; or ln -s $skill $CLAUDE_CONFIG_DIR/skills/$name
        end
        command claude $argv
    else
        command claude $argv
    end
end
