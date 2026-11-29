-- كمون is no longer assumed to be in every kitchen: the user picks it like any other spice.
update ingredient
set staple = false,
    selectable = true,
    category = 'SPICES',
    emoji = coalesce(emoji, '🧂')
where name = 'كمون';
