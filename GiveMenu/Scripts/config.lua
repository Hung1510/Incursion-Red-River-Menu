-- GiveMenu settings. Edit, save, restart the game.
return {
    -- Key that opens and closes the menu (UE4SS Key name: F9, F11, INS, ...).
    open_key = "F9",

    -- While the menu is open, the game does not get your keyboard or mouse (typing a search does not
    -- move you, reload, or turn the camera). Set to false if this ever leaves your controls stuck.
    block_game_input = true,

    -- Text size in the menu.
    font_size = 15,

    -- Where the menu first opens (pixels from the top-left). After you drag it, the new place is
    -- remembered in GiveMenu/position.txt (delete that file to go back to this).
    x = 80,
    y = 80,

    -- Largest amount you can type.
    max_amount = 9999999,

    -- Safety cap: the game's AddItem ignores stack limits, so big amounts are given one stack per call.
    -- This caps how many calls one Give may make.
    max_calls = 300,

    -- How many items "Recent" remembers.
    recent_size = 20,
}
