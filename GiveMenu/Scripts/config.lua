-- GiveMenu settings. Edit, save, restart the game.
return {
    -- Key that opens and closes the menu (UE4SS Key name: F9, F11, INS, ...).
    open_key = "F9",

    -- While the menu is open, the game does not get your keyboard (so typing a search does not move you,
    -- reload, or open the inventory). Set to false if this ever leaves your controls stuck.
    block_game_input = true,

    -- Amount steps for Left / Right.
    amounts = { 1, 2, 3, 5, 10, 20, 30, 50, 60, 100, 200, 300, 500, 1000, 5000, 10000, 50000, 100000, 1000000 },

    -- Rows shown in the list at once.
    visible_rows = 14,

    -- Text size of the panel.
    font_size = 17,

    -- Panel position on screen (pixels from the top-left corner).
    x = 60,
    y = 90,

    -- Safety cap: the game's AddItem ignores stack limits, so big amounts are given one stack per call.
    -- This caps how many calls one Give may make.
    max_calls = 300,

    -- How many items "Recent" remembers.
    recent_size = 20,
}
