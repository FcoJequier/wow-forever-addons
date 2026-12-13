local addonName, ns = ...

local ItemCatalog = {}
ns.ItemCatalog = ItemCatalog

local DEFAULT_ICON = 134400

local CATALOG = {
	-- Pociones (Potions)
	{ id = 118,   name = "Minor Healing Potion",            es = "Poción de sanación menor",              cat = "Pociones" },
	{ id = 858,   name = "Lesser Healing Potion",           es = "Poción de sanación inferior",           cat = "Pociones" },
	{ id = 929,   name = "Healing Potion",                  es = "Poción de sanación",                    cat = "Pociones" },
	{ id = 1710,  name = "Greater Healing Potion",          es = "Poción de sanación superior",           cat = "Pociones" },
	{ id = 3928,  name = "Superior Healing Potion",         es = "Poción de sanación excelente",          cat = "Pociones" },
	{ id = 13446, name = "Major Healing Potion",            es = "Poción de sanación sublime",            cat = "Pociones" },
	{ id = 2455,  name = "Minor Mana Potion",               es = "Poción de maná menor",                  cat = "Pociones" },
	{ id = 3385,  name = "Lesser Mana Potion",              es = "Poción de maná inferior",               cat = "Pociones" },
	{ id = 3827,  name = "Mana Potion",                     es = "Poción de maná",                        cat = "Pociones" },
	{ id = 6149,  name = "Greater Mana Potion",             es = "Poción de maná superior",               cat = "Pociones" },
	{ id = 13443, name = "Superior Mana Potion",            es = "Poción de maná excelente",              cat = "Pociones" },
	{ id = 13444, name = "Major Mana Potion",               es = "Poción de maná sublime",                cat = "Pociones" },
	{ id = 18253, name = "Major Rejuvenation Potion",       es = "Poción de rejuvenecimiento sublime",    cat = "Pociones" },
	{ id = 2459,  name = "Swiftness Potion",                es = "Poción de presteza",                    cat = "Pociones" },
	{ id = 5634,  name = "Free Action Potion",              es = "Poción de acción libre",                cat = "Pociones" },
	{ id = 20008, name = "Living Action Potion",            es = "Poción de acción viva",                 cat = "Pociones" },
	{ id = 3823,  name = "Lesser Invisibility Potion",      es = "Poción de invisibilidad inferior",      cat = "Pociones" },
	{ id = 9172,  name = "Invisibility Potion",             es = "Poción de invisibilidad",               cat = "Pociones" },
	{ id = 3387,  name = "Limited Invulnerability Potion",  es = "Poción de invulnerabilidad limitada",   cat = "Pociones" },
	{ id = 9030,  name = "Restorative Potion",              es = "Poción restauradora",                   cat = "Pociones" },
	{ id = 13462, name = "Purification Potion",             es = "Poción de purificación",                cat = "Pociones" },
	{ id = 5631,  name = "Rage Potion",                     es = "Poción de ira",                         cat = "Pociones" },
	{ id = 5633,  name = "Great Rage Potion",               es = "Gran poción de ira",                    cat = "Pociones" },
	{ id = 13442, name = "Mighty Rage Potion",              es = "Poción de ira poderosa",                cat = "Pociones" },
	{ id = 13455, name = "Greater Stoneshield Potion",      es = "Poción de escudo de piedra superior",   cat = "Pociones" },
	{ id = 9036,  name = "Magic Resistance Potion",         es = "Poción de resistencia mágica",          cat = "Pociones" },
	{ id = 6049,  name = "Fire Protection Potion",          es = "Poción de protección contra el Fuego",  cat = "Pociones" },
	{ id = 13457, name = "Greater Fire Protection Potion",  es = "Poción de protección al Fuego sup.",    cat = "Pociones" },
	{ id = 6050,  name = "Frost Protection Potion",         es = "Poción de protección contra la Escarcha", cat = "Pociones" },
	{ id = 13456, name = "Greater Frost Protection Potion", es = "Poción de protección a la Escarcha sup.", cat = "Pociones" },
	{ id = 6052,  name = "Nature Protection Potion",        es = "Poción de protección contra la Naturaleza", cat = "Pociones" },
	{ id = 13458, name = "Greater Nature Protection Potion", es = "Poción de protección a la Naturaleza sup.", cat = "Pociones" },
	{ id = 6048,  name = "Shadow Protection Potion",        es = "Poción de protección contra las Sombras", cat = "Pociones" },
	{ id = 13459, name = "Greater Shadow Protection Potion", es = "Poción de protección a las Sombras sup.", cat = "Pociones" },
	{ id = 13461, name = "Greater Arcane Protection Potion", es = "Poción de protección Arcana sup.",      cat = "Pociones" },
	{ id = 12190, name = "Dreamless Sleep Potion",          es = "Poción de letargo sin sueños",          cat = "Pociones" },
	{ id = 20002, name = "Greater Dreamless Sleep Potion",  es = "Poción de letargo sin sueños superior", cat = "Pociones" },
	{ id = 12662, name = "Demonic Rune",                    es = "Runa demoníaca",                        cat = "Pociones" },
	{ id = 20520, name = "Dark Rune",                       es = "Runa oscura",                           cat = "Pociones" },
	{ id = 7676,  name = "Thistle Tea",                     es = "Té de cardo",                           cat = "Pociones" },

	-- Elixires y Frascos (Elixirs & Flasks)
	{ id = 2454,  name = "Elixir of Lion's Strength",       es = "Elixir de fuerza de león",              cat = "Elixires" },
	{ id = 3391,  name = "Elixir of Ogre's Strength",       es = "Elixir de fuerza de ogro",              cat = "Elixires" },
	{ id = 9206,  name = "Elixir of Giants",                es = "Elixir de gigantes",                    cat = "Elixires" },
	{ id = 3390,  name = "Elixir of Lesser Agility",        es = "Elixir de agilidad inferior",           cat = "Elixires" },
	{ id = 8949,  name = "Elixir of Agility",               es = "Elixir de agilidad",                    cat = "Elixires" },
	{ id = 9187,  name = "Elixir of Greater Agility",       es = "Elixir de agilidad superior",           cat = "Elixires" },
	{ id = 13452, name = "Elixir of the Mongoose",          es = "Elixir de la mangosta",                 cat = "Elixires" },
	{ id = 3383,  name = "Elixir of Wisdom",                es = "Elixir de sabiduría",                   cat = "Elixires" },
	{ id = 9179,  name = "Elixir of Greater Intellect",     es = "Elixir de intelecto superior",          cat = "Elixires" },
	{ id = 9155,  name = "Arcane Elixir",                   es = "Elixir Arcano",                         cat = "Elixires" },
	{ id = 13454, name = "Greater Arcane Elixir",           es = "Elixir Arcano superior",                cat = "Elixires" },
	{ id = 9264,  name = "Elixir of Shadow Power",          es = "Elixir de poder de las Sombras",        cat = "Elixires" },
	{ id = 6373,  name = "Elixir of Firepower",             es = "Elixir de poder de Fuego",              cat = "Elixires" },
	{ id = 21546, name = "Elixir of Greater Firepower",     es = "Elixir de poder de Fuego superior",     cat = "Elixires" },
	{ id = 17708, name = "Elixir of Frost Power",           es = "Elixir de poder de Escarcha",           cat = "Elixires" },
	{ id = 13447, name = "Elixir of the Sages",             es = "Elixir de los sabios",                  cat = "Elixires" },
	{ id = 3825,  name = "Elixir of Fortitude",             es = "Elixir de entereza",                    cat = "Elixires" },
	{ id = 3389,  name = "Elixir of Defense",               es = "Elixir de defensa",                     cat = "Elixires" },
	{ id = 8951,  name = "Elixir of Greater Defense",       es = "Elixir de defensa superior",            cat = "Elixires" },
	{ id = 13445, name = "Elixir of Superior Defense",      es = "Elixir de defensa excelente",           cat = "Elixires" },
	{ id = 3388,  name = "Strong Troll's Blood Elixir",     es = "Elixir de sangre de trol fuerte",       cat = "Elixires" },
	{ id = 20004, name = "Major Troll's Blood Potion",      es = "Poción de sangre de trol sublime",      cat = "Elixires" },
	{ id = 20007, name = "Mageblood Potion",                es = "Poción de sangre de mago",              cat = "Elixires" },
	{ id = 13453, name = "Elixir of Brute Force",           es = "Elixir de fuerza bruta",                cat = "Elixires" },
	{ id = 3386,  name = "Elixir of Poison Resistance",     es = "Elixir de resistencia al veneno",       cat = "Elixires" },
	{ id = 12820, name = "Winterfall Firewater",            es = "Aguardiente de los Nevada",             cat = "Elixires" },
	{ id = 12451, name = "Juju Power",                      es = "Poder juju",                            cat = "Elixires" },
	{ id = 12462, name = "Juju Might",                      es = "Poderío juju",                          cat = "Elixires" },
	{ id = 13510, name = "Flask of the Titans",             es = "Frasco de los titanes",                 cat = "Elixires" },
	{ id = 13512, name = "Flask of Supreme Power",          es = "Frasco de poder supremo",               cat = "Elixires" },
	{ id = 13511, name = "Flask of Distilled Wisdom",       es = "Frasco de sabiduría destilada",         cat = "Elixires" },
	{ id = 13513, name = "Flask of Chromatic Resistance",   es = "Frasco de resistencia cromática",       cat = "Elixires" },

	-- Comida y Bebida (Food & Water)
	{ id = 5350,  name = "Conjured Water",                  es = "Agua conjurada",                        cat = "Comida y Bebida" },
	{ id = 2288,  name = "Conjured Fresh Water",            es = "Agua fresca conjurada",                 cat = "Comida y Bebida" },
	{ id = 2136,  name = "Conjured Purified Water",         es = "Agua purificada conjurada",             cat = "Comida y Bebida" },
	{ id = 3772,  name = "Conjured Spring Water",           es = "Agua de manantial conjurada",           cat = "Comida y Bebida" },
	{ id = 8077,  name = "Conjured Mineral Water",          es = "Agua mineral conjurada",                cat = "Comida y Bebida" },
	{ id = 8078,  name = "Conjured Sparkling Water",        es = "Agua con gas conjurada",                cat = "Comida y Bebida" },
	{ id = 8079,  name = "Conjured Crystal Water",          es = "Agua de cristal conjurada",             cat = "Comida y Bebida" },
	{ id = 159,   name = "Refreshing Spring Water",         es = "Agua de manantial refrescante",         cat = "Comida y Bebida" },
	{ id = 1179,  name = "Ice Cold Milk",                   es = "Leche helada",                          cat = "Comida y Bebida" },
	{ id = 1205,  name = "Melon Juice",                     es = "Zumo de melón",                         cat = "Comida y Bebida" },
	{ id = 1708,  name = "Sweet Nectar",                    es = "Néctar dulce",                          cat = "Comida y Bebida" },
	{ id = 1645,  name = "Moonberry Juice",                 es = "Zumo de baya lunar",                    cat = "Comida y Bebida" },
	{ id = 8766,  name = "Morning Glory Dew",               es = "Rocío de gloria de la mañana",          cat = "Comida y Bebida" },
	{ id = 4540,  name = "Tough Hunk of Bread",             es = "Trozo de pan duro",                     cat = "Comida y Bebida" },
	{ id = 2287,  name = "Haunch of Meat",                  es = "Cuarto trasero de carne",               cat = "Comida y Bebida" },
	{ id = 3770,  name = "Mutton Chop",                     es = "Chuleta de cordero",                    cat = "Comida y Bebida" },
	{ id = 3771,  name = "Wild Hog Shank",                  es = "Jarrete de jabalí salvaje",             cat = "Comida y Bebida" },
	{ id = 4599,  name = "Cured Ham Steak",                 es = "Filete de jamón curado",                cat = "Comida y Bebida" },
	{ id = 6887,  name = "Spotted Yellowtail",              es = "Jurel moteado",                         cat = "Comida y Bebida" },
	{ id = 8932,  name = "Alterac Swiss",                   es = "Queso suizo de Alterac",                cat = "Comida y Bebida" },
	{ id = 8952,  name = "Roasted Quail",                   es = "Codorniz asada",                        cat = "Comida y Bebida" },
	{ id = 13889, name = "Spinefin Halibut",                es = "Halibut aletaespina",                   cat = "Comida y Bebida" },
	{ id = 12218, name = "Monster Omelet",                  es = "Tortilla monstruo",                     cat = "Comida y Bebida" },
	{ id = 18045, name = "Tender Wolf Steak",               es = "Filete de lobo tierno",                 cat = "Comida y Bebida" },
	{ id = 20452, name = "Smoked Desert Dumplings",         es = "Albóndigas ahumadas del desierto",      cat = "Comida y Bebida" },
	{ id = 13928, name = "Grilled Squid",                   es = "Calamar a la parrilla",                 cat = "Comida y Bebida" },
	{ id = 13931, name = "Nightfin Soup",                   es = "Sopa de aleta nocturna",                cat = "Comida y Bebida" },
	{ id = 18254, name = "Runn Tum Tuber Surprise",         es = "Sorpresa de tubérculo Runn Tum",        cat = "Comida y Bebida" },
	{ id = 21072, name = "Smoked Sagefish",                 es = "Sabiola ahumada",                       cat = "Comida y Bebida" },
	{ id = 21217, name = "Sagefish Delight",                es = "Delicia de sabiola",                    cat = "Comida y Bebida" },
	{ id = 13810, name = "Blessed Sunfruit",                es = "Fruta del sol bendita",                 cat = "Comida y Bebida" },
	{ id = 13813, name = "Blessed Sunfruit Juice",          es = "Zumo de fruta del sol bendita",         cat = "Comida y Bebida" },
	{ id = 12217, name = "Dragonbreath Chili",              es = "Chile aliento de dragón",               cat = "Comida y Bebida" },
	{ id = 21151, name = "Rumsey Rum Black Label",          es = "Ron de Rumsey etiqueta negra",          cat = "Comida y Bebida" },
	{ id = 21023, name = "Dirge's Kickin' Chimaerok Chops", es = "Chuletas de quimerok potentes de Dirge", cat = "Comida y Bebida" },

	-- Vendas (Bandages)
	{ id = 1250,  name = "Linen Bandage",                   es = "Venda de lino",                         cat = "Vendas" },
	{ id = 1251,  name = "Heavy Linen Bandage",             es = "Venda de lino gruesa",                  cat = "Vendas" },
	{ id = 3530,  name = "Wool Bandage",                    es = "Venda de lana",                         cat = "Vendas" },
	{ id = 3531,  name = "Heavy Wool Bandage",              es = "Venda de lana gruesa",                  cat = "Vendas" },
	{ id = 6450,  name = "Silk Bandage",                    es = "Venda de seda",                         cat = "Vendas" },
	{ id = 6451,  name = "Heavy Silk Bandage",              es = "Venda de seda gruesa",                  cat = "Vendas" },
	{ id = 8544,  name = "Mageweave Bandage",               es = "Venda de tejido mágico",                cat = "Vendas" },
	{ id = 8545,  name = "Heavy Mageweave Bandage",         es = "Venda de tejido mágico gruesa",         cat = "Vendas" },
	{ id = 14529, name = "Runecloth Bandage",               es = "Venda de paño rúnico",                  cat = "Vendas" },
	{ id = 14530, name = "Heavy Runecloth Bandage",         es = "Venda de paño rúnico gruesa",           cat = "Vendas" },

	-- Venenos, Piedras de afilar, Contrapesos y Aceites (Weapon Enchants & Oils)
	{ id = 21927, name = "Instant Poison VI",               es = "Veneno instantáneo VI",                 cat = "Venenos y Aceites" },
	{ id = 20844, name = "Deadly Poison V",                 es = "Veneno mortal V",                       cat = "Venenos y Aceites" },
	{ id = 3776,  name = "Crippling Poison II",             es = "Veneno entorpecedor II",                cat = "Venenos y Aceites" },
	{ id = 9186,  name = "Mind-numbing Poison III",         es = "Veneno de aturdimiento mental III",     cat = "Venenos y Aceites" },
	{ id = 10922, name = "Wound Poison IV",                 es = "Veneno hiriente IV",                    cat = "Venenos y Aceites" },
	{ id = 2862,  name = "Rough Sharpening Stone",          es = "Piedra de afilar burda",                cat = "Venenos y Aceites" },
	{ id = 2863,  name = "Coarse Sharpening Stone",         es = "Piedra de afilar gruesa",               cat = "Venenos y Aceites" },
	{ id = 2871,  name = "Heavy Sharpening Stone",          es = "Piedra de afilar pesada",               cat = "Venenos y Aceites" },
	{ id = 7964,  name = "Solid Sharpening Stone",          es = "Piedra de afilar sólida",               cat = "Venenos y Aceites" },
	{ id = 12404, name = "Dense Sharpening Stone",          es = "Piedra de afilar densa",                cat = "Venenos y Aceites" },
	{ id = 18262, name = "Elemental Sharpening Stone",      es = "Piedra de afilar elemental",            cat = "Venenos y Aceites" },
	{ id = 23122, name = "Consecrated Sharpening Stone",    es = "Piedra de afilar consagrada",           cat = "Venenos y Aceites" },
	{ id = 3239,  name = "Rough Weightstone",               es = "Contrapeso burdo",                      cat = "Venenos y Aceites" },
	{ id = 3240,  name = "Coarse Weightstone",              es = "Contrapeso grueso",                     cat = "Venenos y Aceites" },
	{ id = 3241,  name = "Heavy Weightstone",               es = "Contrapeso pesado",                     cat = "Venenos y Aceites" },
	{ id = 7965,  name = "Solid Weightstone",               es = "Contrapeso sólido",                     cat = "Venenos y Aceites" },
	{ id = 12643, name = "Dense Weightstone",               es = "Contrapeso denso",                      cat = "Venenos y Aceites" },
	{ id = 20744, name = "Minor Wizard Oil",                es = "Aceite de zahorí menor",                cat = "Venenos y Aceites" },
	{ id = 20746, name = "Lesser Wizard Oil",               es = "Aceite de zahorí inferior",             cat = "Venenos y Aceites" },
	{ id = 20750, name = "Wizard Oil",                      es = "Aceite de zahorí",                      cat = "Venenos y Aceites" },
	{ id = 20749, name = "Brilliant Wizard Oil",            es = "Aceite de zahorí brillante",            cat = "Venenos y Aceites" },
	{ id = 20745, name = "Minor Mana Oil",                  es = "Aceite de maná menor",                  cat = "Venenos y Aceites" },
	{ id = 20747, name = "Lesser Mana Oil",                 es = "Aceite de maná inferior",               cat = "Venenos y Aceites" },
	{ id = 20748, name = "Brilliant Mana Oil",              es = "Aceite de maná brillante",              cat = "Venenos y Aceites" },

	-- Munición (Ammo)
	{ id = 2512,  name = "Rough Arrow",                     es = "Flecha burda",                          cat = "Munición" },
	{ id = 2515,  name = "Sharp Arrow",                     es = "Flecha afilada",                        cat = "Munición" },
	{ id = 3030,  name = "Razor Arrow",                     es = "Flecha navaja",                         cat = "Munición" },
	{ id = 11285, name = "Jagged Arrow",                    es = "Flecha dentada",                        cat = "Munición" },
	{ id = 18042, name = "Thorium Headed Arrow",            es = "Flecha con punta de torio",             cat = "Munición" },
	{ id = 12654, name = "Doomshot",                        es = "Tiro letal",                            cat = "Munición" },
	{ id = 2516,  name = "Light Shot",                      es = "Bala ligera",                           cat = "Munición" },
	{ id = 2519,  name = "Heavy Shot",                      es = "Bala pesada",                           cat = "Munición" },
	{ id = 3033,  name = "Solid Shot",                      es = "Bala sólida",                           cat = "Munición" },
	{ id = 11284, name = "Accurate Slugs",                  es = "Proyectil certero",                     cat = "Munición" },
	{ id = 15997, name = "Thorium Shells",                  es = "Proyectiles de torio",                  cat = "Munición" },

	-- Reactivos y Utilidad (Class Reagents & Utility)
	{ id = 17030, name = "Ankh",                            es = "Anj",                                   cat = "Reactivos" },
	{ id = 17033, name = "Symbol of Divinity",              es = "Símbolo de divinidad",                  cat = "Reactivos" },
	{ id = 21177, name = "Symbol of Kings",                 es = "Símbolo de reyes",                      cat = "Reactivos" },
	{ id = 17028, name = "Holy Candle",                     es = "Vela sagrada",                          cat = "Reactivos" },
	{ id = 17029, name = "Sacred Candle",                   es = "Vela sacra",                            cat = "Reactivos" },
	{ id = 17020, name = "Arcane Powder",                   es = "Polvo Arcano",                          cat = "Reactivos" },
	{ id = 17031, name = "Rune of Teleportation",           es = "Runa de teletransporte",                cat = "Reactivos" },
	{ id = 17032, name = "Rune of Portals",                 es = "Runa de portales",                      cat = "Reactivos" },
	{ id = 17056, name = "Light Feather",                   es = "Pluma ligera",                          cat = "Reactivos" },
	{ id = 17021, name = "Wild Berries",                    es = "Bayas silvestres",                      cat = "Reactivos" },
	{ id = 17026, name = "Wild Thornroot",                  es = "Raíz de espino silvestre",              cat = "Reactivos" },
	{ id = 17034, name = "Maple Seed",                      es = "Semilla de arce",                       cat = "Reactivos" },
	{ id = 17035, name = "Stranglethorn Seed",              es = "Semilla de Tuercespina",                cat = "Reactivos" },
	{ id = 17038, name = "Ironwood Seed",                   es = "Semilla de maderaférrea",               cat = "Reactivos" },
	{ id = 5565,  name = "Infernal Stone",                  es = "Piedra infernal",                       cat = "Reactivos" },
	{ id = 16583, name = "Demonic Figurine",                es = "Figurilla demoníaca",                   cat = "Reactivos" },
	{ id = 5140,  name = "Flash Powder",                    es = "Polvo cegador",                         cat = "Reactivos" },
	{ id = 5530,  name = "Blinding Powder",                 es = "Polvo de ceguera",                      cat = "Reactivos" },
	{ id = 17058, name = "Fish Oil",                        es = "Aceite de pescado",                     cat = "Reactivos" },
	{ id = 17057, name = "Shiny Fish Scales",               es = "Escamas de pez brillantes",             cat = "Reactivos" },
	{ id = 10646, name = "Goblin Sapper Charge",            es = "Carga de zapador goblin",               cat = "Reactivos" },
	{ id = 18641, name = "Dense Dynamite",                  es = "Dinamita densa",                        cat = "Reactivos" },
	{ id = 8529,  name = "Noggenfogger Elixir",             es = "Elixir de Tragonublo",                  cat = "Reactivos" },

	-- Pergaminos (Scrolls)
	{ id = 1477,  name = "Scroll of Agility II",            es = "Pergamino de agilidad II",              cat = "Pergaminos" },
	{ id = 2289,  name = "Scroll of Strength II",           es = "Pergamino de fuerza II",                cat = "Pergaminos" },
	{ id = 2290,  name = "Scroll of Intellect II",          es = "Pergamino de intelecto II",             cat = "Pergaminos" },
	{ id = 4419,  name = "Scroll of Intellect III",         es = "Pergamino de intelecto III",            cat = "Pergaminos" },
	{ id = 4421,  name = "Scroll of Protection III",        es = "Pergamino de protección III",           cat = "Pergaminos" },
	{ id = 4422,  name = "Scroll of Stamina III",           es = "Pergamino de aguante III",              cat = "Pergaminos" },
	{ id = 4424,  name = "Scroll of Spirit III",            es = "Pergamino de espíritu III",             cat = "Pergaminos" },
	{ id = 4425,  name = "Scroll of Agility III",           es = "Pergamino de agilidad III",             cat = "Pergaminos" },
	{ id = 4426,  name = "Scroll of Strength III",          es = "Pergamino de fuerza III",               cat = "Pergaminos" },
	{ id = 10305, name = "Scroll of Protection IV",         es = "Pergamino de protección IV",            cat = "Pergaminos" },
	{ id = 10306, name = "Scroll of Spirit IV",             es = "Pergamino de espíritu IV",              cat = "Pergaminos" },
	{ id = 10307, name = "Scroll of Stamina IV",            es = "Pergamino de aguante IV",               cat = "Pergaminos" },
	{ id = 10308, name = "Scroll of Intellect IV",          es = "Pergamino de intelecto IV",             cat = "Pergaminos" },
	{ id = 10309, name = "Scroll of Agility IV",            es = "Pergamino de agilidad IV",              cat = "Pergaminos" },
	{ id = 10310, name = "Scroll of Strength IV",           es = "Pergamino de fuerza IV",                cat = "Pergaminos" },

	-- Consumibles y reactivos específicos de WoW: Forever (verificados en Build 1.60.1)
	{ id = 3824,   name = "Shadow Oil",                      es = "Aceite de las Sombras",                 cat = "Venenos y Aceites" },
	{ id = 3829,   name = "Frost Oil",                       es = "Aceite de Escarcha",                    cat = "Venenos y Aceites" },
	{ id = 8956,   name = "Oil of Immolation",               es = "Aceite de inmolación",                  cat = "Pociones" },
	{ id = 2457,   name = "Elixir of Minor Agility",         es = "Elixir de agilidad menor",              cat = "Elixires" },
	{ id = 2458,   name = "Elixir of Minor Fortitude",       es = "Elixir de entereza menor",              cat = "Elixires" },
	{ id = 5997,   name = "Elixir of Minor Defense",         es = "Elixir de defensa menor",               cat = "Elixires" },
	{ id = 247754, name = "Minor Arcane Elixir",             es = "Elixir arcano menor",                   cat = "Elixires" },
	{ id = 250342, name = "Lesser Arcane Elixir",            es = "Elixir arcano inferior",                cat = "Elixires" },
	{ id = 247755, name = "Elixir of Minor Force",           es = "Elixir de fuerza menor",                cat = "Elixires" },
	{ id = 250328, name = "Elixir of Cunning",               es = "Elixir de astucia",                     cat = "Elixires" },
	{ id = 250329, name = "Elixir of the Phalanx",           es = "Elixir de la falange",                  cat = "Elixires" },
	{ id = 250330, name = "Minor Cleric's Elixir",           es = "Elixir de clérigo menor",               cat = "Elixires" },
	{ id = 250331, name = "Lesser Cleric's Elixir",          es = "Elixir de clérigo inferior",            cat = "Elixires" },
	{ id = 250332, name = "Cleric's Elixir",                 es = "Elixir de clérigo",                     cat = "Elixires" },
	{ id = 250333, name = "Greater Cleric's Elixir",         es = "Elixir de clérigo superior",            cat = "Elixires" },
	{ id = 250334, name = "Elixir of Fortitude",             es = "Elixir de entereza (Forever)",          cat = "Elixires" },
	{ id = 250335, name = "Elixir of Greater Fortitude",     es = "Elixir de entereza superior",           cat = "Elixires" },
	{ id = 250336, name = "Elixir of Wicked Regeneration",   es = "Elixir de regeneración maligna",        cat = "Elixires" },
	{ id = 250337, name = "Elixir of the Owl",               es = "Elixir del búho",                       cat = "Elixires" },
	{ id = 250338, name = "Elixir of Sages",                 es = "Elixir de sabios (Forever)",            cat = "Elixires" },
	{ id = 250339, name = "Minor Mageblood Elixir",          es = "Elixir de sangre de mago menor",        cat = "Elixires" },
	{ id = 250340, name = "Lesser Mageblood Elixir",         es = "Elixir de sangre de mago inferior",     cat = "Elixires" },
	{ id = 250341, name = "Greater Mageblood Elixir",        es = "Elixir de sangre de mago superior",     cat = "Elixires" },
	{ id = 250343, name = "Elixir of Nature Power",          es = "Elixir de poder de la Naturaleza",      cat = "Elixires" },
	{ id = 250344, name = "Elixir of Minor Spirit",          es = "Elixir de espíritu menor",              cat = "Elixires" },
	{ id = 250345, name = "Elixir of Lesser Spirit",         es = "Elixir de espíritu inferior",           cat = "Elixires" },
	{ id = 250346, name = "Elixir of Spirit",                es = "Elixir de espíritu",                    cat = "Elixires" },
	{ id = 250347, name = "Elixir of Greater Spirit",        es = "Elixir de espíritu superior",           cat = "Elixires" },
	{ id = 250348, name = "Elixir of the Whale",             es = "Elixir de la ballena",                  cat = "Elixires" },
	{ id = 250349, name = "Elixir of Strength",              es = "Elixir de fuerza",                      cat = "Elixires" },
	{ id = 250350, name = "Elixir of Ferocity",              es = "Elixir de ferocidad",                   cat = "Elixires" },
	{ id = 250351, name = "Elixir of the Grizzly",           es = "Elixir del oso pardo",                  cat = "Elixires" },
	{ id = 250353, name = "Elixir of Lesser Intellect",      es = "Elixir de intelecto inferior",          cat = "Elixires" },
	{ id = 250354, name = "Elixir of Intellect",             es = "Elixir de intelecto",                   cat = "Elixires" },
	{ id = 250932, name = "Minor Spellblasting Potion",      es = "Poción de descarga mágica menor",       cat = "Pociones" },
	{ id = 250933, name = "Lesser Spellblasting Potion",     es = "Poción de descarga mágica inferior",    cat = "Pociones" },
	{ id = 250934, name = "Spellblasting Potion",            es = "Poción de descarga mágica",             cat = "Pociones" },
	{ id = 250935, name = "Greater Spellblasting Potion",    es = "Poción de descarga mágica superior",    cat = "Pociones" },
	{ id = 250936, name = "Superior Spellblasting Potion",   es = "Poción de descarga mágica excelente",   cat = "Pociones" },
	{ id = 250937, name = "Major Spellblasting Potion",      es = "Poción de descarga mágica sublime",     cat = "Pociones" },
	{ id = 250938, name = "Minor Frenzy Potion",             es = "Poción de frenesí menor",               cat = "Pociones" },
	{ id = 250939, name = "Lesser Frenzy Potion",            es = "Poción de frenesí inferior",            cat = "Pociones" },
	{ id = 250940, name = "Frenzy Potion",                   es = "Poción de frenesí",                     cat = "Pociones" },
	{ id = 250941, name = "Greater Frenzy Potion",           es = "Poción de frenesí superior",            cat = "Pociones" },
	{ id = 250942, name = "Superior Frenzy Potion",          es = "Poción de frenesí excelente",           cat = "Pociones" },
	{ id = 250943, name = "Major Frenzy Potion",             es = "Poción de frenesí sublime",             cat = "Pociones" },
	{ id = 250944, name = "Minor Mender's Potion",           es = "Poción de aliviador menor",             cat = "Pociones" },
	{ id = 250945, name = "Lesser Mender's Potion",          es = "Poción de aliviador inferior",          cat = "Pociones" },
	{ id = 250946, name = "Mender's Potion",                 es = "Poción de aliviador",                   cat = "Pociones" },
	{ id = 250947, name = "Greater Mender's Potion",         es = "Poción de aliviador superior",          cat = "Pociones" },
	{ id = 250948, name = "Superior Mender's Potion",        es = "Poción de aliviador excelente",         cat = "Pociones" },
	{ id = 250949, name = "Major Mender's Potion",           es = "Poción de aliviador sublime",           cat = "Pociones" },
	{ id = 274273, name = "Flask of Natural Accuracy",       es = "Frasco de precisión natural",           cat = "Elixires" },
	{ id = 274274, name = "Flask of Natural Aggression",     es = "Frasco de agresión natural",            cat = "Elixires" },
	{ id = 274275, name = "Flask of Natural Precision",      es = "Frasco de exactitud natural",           cat = "Elixires" },
	{ id = 274276, name = "Flask of Natural Swiftness",      es = "Frasco de celeridad natural",           cat = "Elixires" },
	{ id = 250065, name = "Savory Stag Sliders",             es = "Minihamburguesas de venado",            cat = "Comida y Bebida" },
	{ id = 250068, name = "Savory Turtle Stew",              es = "Estofado de tortuga sabroso",           cat = "Comida y Bebida" },
	{ id = 250071, name = "Steaming Stag Steak",             es = "Filete de venado humeante",             cat = "Comida y Bebida" },
	{ id = 250072, name = "Swiftstrike Steak",               es = "Filete golpe veloz",                    cat = "Comida y Bebida" },
	{ id = 250074, name = "Bear Brisket",                    es = "Pecho de oso",                          cat = "Comida y Bebida" },
	{ id = 250081, name = "Clam Linguine",                   es = "Linguini de almejas",                   cat = "Comida y Bebida" },
	{ id = 263509, name = "Skywall Souffle",                 es = "Suflé Muro Celeste",                    cat = "Comida y Bebida" },
	{ id = 250327, name = "Potion of Predatory Senses",      es = "Poción de sentidos depredadores",       cat = "Pociones" },
	{ id = 212982, name = "Squall-breakers Potion",          es = "Poción rompetormentas",                 cat = "Pociones" },
	{ id = 227813, name = "Drinkable Stratholme Holy Water", es = "Agua bendita bebible de Stratholme",    cat = "Pociones" },
	{ id = 226374, name = "Occult Poison I",                 es = "Veneno oculto I",                       cat = "Venenos y Aceites" },
	{ id = 234444, name = "Occult Poison II",                es = "Veneno oculto II",                      cat = "Venenos y Aceites" },
	{ id = 252027, name = "Gustberry Juice",                 es = "Zumo de baya ráfaga",                   cat = "Comida y Bebida" },
	{ id = 285359, name = "Warm Apple Juice",                es = "Zumo de manzana tibio",                 cat = "Comida y Bebida" },
	{ id = 274387, name = "Swiftfeather Arrow",              es = "Flecha pluma veloz",                    cat = "Munición" },
	{ id = 274388, name = "Swiftstrike Shot",                es = "Disparo golpe veloz",                   cat = "Munición" },
	{ id = 215127, name = "High-Yield Radiation Bomb",       es = "Bomba de radiación de alto rendimiento", cat = "Reactivos" },
	{ id = 215168, name = "Ez-Thro Radiation Bomb",          es = "Bomba de radiación fácil",              cat = "Reactivos" },
	{ id = 219326, name = "Seed of Renewal",                 es = "Semilla de renovación",                 cat = "Reactivos" },
}

local CATALOG_BY_ID = {}
for i = 1, #CATALOG do
	CATALOG_BY_ID[CATALOG[i].id] = CATALOG[i]
end

local CLASS_ROLES = {
	SHAMAN = {
		{ key = "MELEE",  label = "Mejora (Melee)" },
		{ key = "CASTER", label = "Elemental (Caster)" },
		{ key = "HEALER", label = "Restauración (Healer)" },
	},
	WARRIOR = {
		{ key = "MELEE", label = "DPS (Furia / Armas)" },
		{ key = "TANK",  label = "Tanque (Protección)" },
	},
	PALADIN = {
		{ key = "MELEE",  label = "Reprensión (Melee)" },
		{ key = "TANK",   label = "Protección (Tanque)" },
		{ key = "HEALER", label = "Sagrado (Healer)" },
	},
	DRUID = {
		{ key = "MELEE",  label = "Feral (Melee / Tanque)" },
		{ key = "CASTER", label = "Equilibrio (Caster)" },
		{ key = "HEALER", label = "Restauración (Healer)" },
	},
	PRIEST = {
		{ key = "HEALER", label = "Sagrado / Disciplina" },
		{ key = "CASTER", label = "Sombras (DPS)" },
	},
	HUNTER = {
		{ key = "RANGED", label = "Cazador (Arco)" },
		{ key = "GUN",    label = "Cazador (Arma de fuego)" },
	},
	ROGUE = {
		{ key = "MELEE", label = "Pícaro (Venenos y DPS)" },
	},
	MAGE = {
		{ key = "CASTER", label = "Mago (Caster)" },
	},
	WARLOCK = {
		{ key = "CASTER", label = "Brujo (Caster)" },
	},
}

local function GetTierFromLevel(level)
	local lvl = tonumber(level) or 60
	if lvl < 20 then
		return 1
	elseif lvl < 35 then
		return 2
	elseif lvl < 50 then
		return 3
	end
	return 4
end

local function AddPresetItem(list, seen, itemID, qty)
	if not itemID or not qty or qty <= 0 or seen[itemID] then
		return
	end
	seen[itemID] = true
	table.insert(list, { itemID = itemID, qty = qty })
end

local HEAL_POT_BY_TIER    = { 858,    929,    3928,   13446  }
local MANA_POT_BY_TIER    = { 2455,   3385,   6149,   13444  }
local RAGE_POT_BY_TIER    = { 5631,   5631,   5633,   13442  }
local WATER_BY_TIER       = { 159,    1205,   1645,   8766   }
local BANDAGE_BY_TIER     = { 1251,   3531,   8545,   14530  }
local MELEE_FOOD_BY_TIER  = { 2287,   3770,   6887,   250071 } -- Steaming Stag Steak at T4
local AGI_FOOD_BY_TIER    = { 2287,   3770,   6887,   250072 } -- Swiftstrike Steak at T4
local CASTER_FOOD_BY_TIER = { 4540,   3771,   6887,   13931  }
local SHARP_BY_TIER       = { 2862,   2871,   7964,   12404  }
local WEIGHT_BY_TIER      = { 3239,   3241,   7965,   12643  }
local WIZARD_OIL_BY_TIER  = { 20744,  20746,  20750,  20749  } -- Enchanting Wizard Oils (all 4 tiers)
local MANA_OIL_BY_TIER    = { 20745,  20745,  20747,  20748  } -- Enchanting Mana Oils (all 4 tiers)
local ARROW_BY_TIER       = { 2515,   3030,   11285,  18042  }
local BULLET_BY_TIER      = { 2519,   3033,   11284,  15997  }

local STR_ELIXIR_BY_TIER    = { 2454,   3391,   3391,   9206   }
local AGI_ELIXIR_BY_TIER    = { 3390,   8949,   9187,   13452  }
local INT_ELIXIR_BY_TIER    = { 250353, 250354, 9179,   9179   } -- Lesser Int -> Int -> Greater Int
local ARCANE_ELIXIR_BY_TIER = { 247754, 250342, 9155,   13454  } -- Minor -> Lesser -> Arcane -> Greater Arcane
local CLERIC_ELIXIR_BY_TIER = { 250330, 250331, 250332, 250333 } -- Cleric's Elixir line (Forever)
local MAGEBLOOD_BY_TIER     = { 250339, 250340, 250341, 20007  } -- Mageblood line (Forever + Classic)
local FORT_ELIXIR_BY_TIER   = { 2458,   250334, 250335, 250335 } -- Minor -> Fortitude -> Greater Fortitude
local DEF_ELIXIR_BY_TIER    = { 3389,   8951,   8951,   13445  }
local FRENZY_POT_BY_TIER    = { 250938, 250940, 250941, 250943 } -- Frenzy Potion line (Forever)
local SPELLBLAST_POT_BY_TIER= { 250932, 250934, 250935, 250937 } -- Spellblasting Potion line (Forever)
local MENDER_POT_BY_TIER    = { 250944, 250946, 250947, 250949 } -- Mender's Potion line (Forever)
local STR_SCROLL_BY_TIER    = { 2289,   2289,   4426,   10310  }
local AGI_SCROLL_BY_TIER    = { 1477,   1477,   4425,   10309  }
local INT_SCROLL_BY_TIER    = { 2290,   2290,   4419,   10308  }

--- Retorna los roles disponibles para la clase indicada.
function ItemCatalog.GetClassRoles(classFile)
	local cf = type(classFile) == "string" and classFile:upper() or "WARRIOR"
	local roles = CLASS_ROLES[cf] or CLASS_ROLES.WARRIOR
	local copy = {}
	for i = 1, #roles do
		copy[i] = { key = roles[i].key, label = roles[i].label }
	end
	return copy
end

local function Trim(str)
	if type(str) ~= "string" then
		return ""
	end
	return str:match("^%s*(.-)%s*$") or ""
end

local function IsValidItemName(name)
	return type(name) == "string" and name ~= "" and name:sub(1, 6) ~= "Item #" and name ~= "Item desconocido"
end

local function MatchQuery(candidate, q)
	if type(candidate) ~= "string" or candidate == "" then
		return false, false
	end
	local lower = candidate:lower()
	local pos = lower:find(q, 1, true)
	if not pos then
		return false, false
	end
	return true, (pos == 1)
end

local function IsSpanishLocale()
	if GetLocale then
		local ok, loc = pcall(GetLocale)
		if ok and type(loc) == "string" and loc:sub(1, 2) == "es" then
			return true
		end
	end
	return false
end

--- Registra dinámicamente un ítem visto en el caché persistente de la cuenta.
function ItemCatalog.LearnItem(itemID, name, category)
	if not ns.db then
		return false
	end
	local id = tonumber(itemID)
	if not id or id <= 0 then
		return false
	end
	id = math.floor(id)

	if type(name) ~= "string" or name == "" or name:sub(1, 6) == "Item #" then
		return false
	end

	if type(ns.db.itemCache) ~= "table" then
		ns.db.itemCache = {}
	end
	ns.db.itemCache[id] = {
		name = name,
		cat = (type(category) == "string" and category ~= "") and category or "Visto",
	}
	return true
end

--- Busca ítems por nombre (EN/ES/caché) o itemID numérico, priorizando prefijos y catálogo curado.
function ItemCatalog.Search(query, limit)
	local maxResults = tonumber(limit) or 8
	if maxResults < 1 then
		return {}
	end
	maxResults = math.floor(maxResults)

	local q = Trim(query):lower()
	if q == "" then
		return {}
	end

	local itemCache = (ns.db and type(ns.db.itemCache) == "table") and ns.db.itemCache or nil
	local spanish = IsSpanishLocale()
	local seen = {}
	local matches = {}

	-- 1. Catálogo curado (prioridad sourceRank = 1)
	for i = 1, #CATALOG do
		local entry = CATALOG[i]
		local id = entry.id
		local idStr = tostring(id)
		local cached = itemCache and itemCache[id]
		local cachedName = (type(cached) == "table") and cached.name or nil

		local matched = false
		local isPrefix = false

		local fields = { entry.name, entry.es, cachedName, idStr }
		for f = 1, #fields do
			local m, p = MatchQuery(fields[f], q)
			if m then
				matched = true
				if p then
					isPrefix = true
					break
				end
			end
		end

		if matched then
			seen[id] = true
			local apiName, apiIcon
			if ns.Compat and ns.Compat.GetItemDisplayInfo then
				local ok, resName, resIcon = pcall(ns.Compat.GetItemDisplayInfo, id)
				if ok then
					apiName, apiIcon = resName, resIcon
				end
			end
			local displayName = IsValidItemName(apiName) and apiName
				or (IsValidItemName(cachedName) and cachedName)
				or (spanish and entry.es or entry.name)

			table.insert(matches, {
				itemID = id,
				name = displayName,
				category = entry.cat,
				icon = apiIcon or DEFAULT_ICON,
				_isPrefix = isPrefix,
				_sourceRank = 1,
			})
		end
	end

	-- 2. Ítems aprendidos dinámicamente (sourceRank = 2)
	if itemCache then
		for rawID, info in pairs(itemCache) do
			local id = tonumber(rawID)
			if id and id > 0 then
				id = math.floor(id)
				if not seen[id] and type(info) == "table" and IsValidItemName(info.name) then
					local mName, pName = MatchQuery(info.name, q)
					local mID, pID = MatchQuery(tostring(id), q)
					if mName or mID then
						seen[id] = true
						local apiName, apiIcon
						if ns.Compat and ns.Compat.GetItemDisplayInfo then
							local ok, resName, resIcon = pcall(ns.Compat.GetItemDisplayInfo, id)
							if ok then
								apiName, apiIcon = resName, resIcon
							end
						end
						local displayName = IsValidItemName(apiName) and apiName or info.name

						table.insert(matches, {
							itemID = id,
							name = displayName,
							category = (type(info.cat) == "string" and info.cat ~= "") and info.cat or "Visto",
							icon = apiIcon or DEFAULT_ICON,
							_isPrefix = pName or pID,
							_sourceRank = 2,
						})
					end
				end
			end
		end
	end

	table.sort(matches, function(a, b)
		if a._isPrefix ~= b._isPrefix then
			return a._isPrefix
		end
		if a._sourceRank ~= b._sourceRank then
			return a._sourceRank < b._sourceRank
		end
		local nameA = (a.name or ""):lower()
		local nameB = (b.name or ""):lower()
		if nameA ~= nameB then
			return nameA < nameB
		end
		return a.itemID < b.itemID
	end)

	local results = {}
	local count = math.min(maxResults, #matches)
	for i = 1, count do
		local m = matches[i]
		results[i] = {
			itemID = m.itemID,
			name = m.name,
			category = m.category,
			icon = m.icon,
		}
	end
	return results
end

--- Retorna un preset completo escalado por nivel y rol para la clase indicada.
function ItemCatalog.GetClassPreset(classFile, playerLevel, roleKey)
	local cf = type(classFile) == "string" and classFile:upper() or "WARRIOR"
	local lvl = tonumber(playerLevel) or 60
	local tier = GetTierFromLevel(lvl)
	local roles = CLASS_ROLES[cf] or CLASS_ROLES.WARRIOR
	local role = (type(roleKey) == "string" and roleKey ~= "") and roleKey:upper() or roles[1].key

	local list = {}
	local seen = {}

	-- 1. Poción de sanación y vendas (siempre útiles)
	AddPresetItem(list, seen, HEAL_POT_BY_TIER[tier], 5)
	AddPresetItem(list, seen, BANDAGE_BY_TIER[tier], 20)

	local usesMana = (cf ~= "WARRIOR" and cf ~= "ROGUE")
	if usesMana then
		AddPresetItem(list, seen, MANA_POT_BY_TIER[tier], (role == "HEALER") and 10 or 5)
		AddPresetItem(list, seen, WATER_BY_TIER[tier], 20)
	elseif cf == "WARRIOR" then
		AddPresetItem(list, seen, RAGE_POT_BY_TIER[tier], 5)
	elseif cf == "ROGUE" and lvl >= 20 then
		AddPresetItem(list, seen, 7676, 10) -- Thistle Tea
	end

	-- 2. Comida, elixires y buff de arma según rol (sin conflictos de apilamiento ni sobrescritura)
	if role == "MELEE" then
		AddPresetItem(list, seen, MELEE_FOOD_BY_TIER[tier], 10)
		AddPresetItem(list, seen, STR_ELIXIR_BY_TIER[tier], 3)
		AddPresetItem(list, seen, AGI_ELIXIR_BY_TIER[tier], 3)
		AddPresetItem(list, seen, FRENZY_POT_BY_TIER[tier], 5)
		if cf == "SHAMAN" or cf == "PALADIN" then
			AddPresetItem(list, seen, MAGEBLOOD_BY_TIER[tier], 2)
		end
		if cf == "ROGUE" then
			if lvl >= 20 then
				AddPresetItem(list, seen, 21927, 5) -- Instant Poison VI
				AddPresetItem(list, seen, 20844, 5) -- Deadly Poison V
			else
				AddPresetItem(list, seen, SHARP_BY_TIER[tier], 5)
			end
		elseif cf == "WARRIOR" or cf == "PALADIN" then
			AddPresetItem(list, seen, SHARP_BY_TIER[tier], 5)
		end
		-- Nota: se omiten Weightstones en Chamán Mejora (pisa imbuido de clase) y Druida Feral (no aplica en forma)
		if lvl >= 58 then
			AddPresetItem(list, seen, 274274, 1) -- Flask of Natural Aggression
		end
	elseif role == "TANK" then
		AddPresetItem(list, seen, MELEE_FOOD_BY_TIER[tier], 10)
		AddPresetItem(list, seen, DEF_ELIXIR_BY_TIER[tier], 3)
		AddPresetItem(list, seen, FORT_ELIXIR_BY_TIER[tier], 3)
		AddPresetItem(list, seen, SHARP_BY_TIER[tier], 5)
		if lvl >= 45 then
			AddPresetItem(list, seen, 13455, 3) -- Greater Stoneshield Potion
		end
		if lvl >= 58 then
			AddPresetItem(list, seen, 13510, 1) -- Flask of the Titans
		end
	elseif role == "CASTER" then
		AddPresetItem(list, seen, CASTER_FOOD_BY_TIER[tier], 10)
		AddPresetItem(list, seen, ARCANE_ELIXIR_BY_TIER[tier], 3)
		AddPresetItem(list, seen, INT_ELIXIR_BY_TIER[tier], 3)
		AddPresetItem(list, seen, MAGEBLOOD_BY_TIER[tier], 2)
		AddPresetItem(list, seen, SPELLBLAST_POT_BY_TIER[tier], 5)
		AddPresetItem(list, seen, WIZARD_OIL_BY_TIER[tier], 2)
		if (cf == "SHAMAN" or cf == "DRUID") and tier >= 3 then
			AddPresetItem(list, seen, 250343, 3) -- Elixir of Nature Power (Forever)
		elseif (cf == "WARLOCK" or cf == "PRIEST") and tier >= 3 then
			AddPresetItem(list, seen, 9264, 3) -- Elixir of Shadow Power
		elseif cf == "MAGE" and tier >= 3 then
			AddPresetItem(list, seen, (tier >= 4) and 21546 or 6373, 3) -- Firepower
		end
		if lvl >= 58 then
			AddPresetItem(list, seen, 13512, 1) -- Flask of Supreme Power
		end
	elseif role == "HEALER" then
		AddPresetItem(list, seen, CASTER_FOOD_BY_TIER[tier], 10)
		AddPresetItem(list, seen, CLERIC_ELIXIR_BY_TIER[tier], 3)
		AddPresetItem(list, seen, MAGEBLOOD_BY_TIER[tier], 3)
		AddPresetItem(list, seen, INT_ELIXIR_BY_TIER[tier], 3)
		AddPresetItem(list, seen, MENDER_POT_BY_TIER[tier], 5)
		AddPresetItem(list, seen, MANA_OIL_BY_TIER[tier], 2)
		if lvl >= 58 then
			AddPresetItem(list, seen, 13511, 1) -- Flask of Distilled Wisdom
		end
	elseif role == "RANGED" or role == "GUN" then
		local ammoQty = (tier == 1) and 400 or ((tier == 2) and 600 or ((tier == 3) and 800 or 1000))
		AddPresetItem(list, seen, (role == "GUN") and BULLET_BY_TIER[tier] or ARROW_BY_TIER[tier], ammoQty)
		AddPresetItem(list, seen, AGI_FOOD_BY_TIER[tier], 10)
		AddPresetItem(list, seen, AGI_ELIXIR_BY_TIER[tier], 3)
		AddPresetItem(list, seen, FRENZY_POT_BY_TIER[tier], 5)
		AddPresetItem(list, seen, MAGEBLOOD_BY_TIER[tier], 2)
		if lvl >= 58 then
			AddPresetItem(list, seen, 274273, 1) -- Flask of Natural Accuracy
		end
	end

	-- 3. Reactivos de clase filtrados por nivel de desbloqueo
	if cf == "SHAMAN" then
		if lvl >= 22 then AddPresetItem(list, seen, 17058, 10) end -- Fish Oil
		if lvl >= 28 then AddPresetItem(list, seen, 17057, 10) end -- Shiny Fish Scales
		if lvl >= 30 then AddPresetItem(list, seen, 17030, 5)  end -- Ankh
	elseif cf == "PALADIN" then
		if lvl >= 30 then AddPresetItem(list, seen, 17033, 5)  end -- Symbol of Divinity
		if lvl >= 52 then AddPresetItem(list, seen, 21177, 40) end -- Symbol of Kings
	elseif cf == "PRIEST" then
		if lvl >= 48 then AddPresetItem(list, seen, 17028, 20) end -- Holy Candle
		if lvl >= 56 then AddPresetItem(list, seen, 17029, 40) end -- Sacred Candle
		if lvl >= 34 then AddPresetItem(list, seen, 17056, 20) end -- Light Feather
	elseif cf == "MAGE" then
		if lvl >= 20 then AddPresetItem(list, seen, 17031, 10) end -- Rune of Teleportation
		if lvl >= 40 then AddPresetItem(list, seen, 17032, 10) end -- Rune of Portals
		if lvl >= 56 then AddPresetItem(list, seen, 17020, 40) end -- Arcane Powder
		if lvl >= 12 then AddPresetItem(list, seen, 17056, 20) end -- Light Feather
	elseif cf == "WARLOCK" then
		if lvl >= 50 then AddPresetItem(list, seen, 5565,  5) end -- Infernal Stone
		if lvl >= 60 then AddPresetItem(list, seen, 16583, 5) end -- Demonic Figurine
	elseif cf == "DRUID" then
		if lvl >= 20 then AddPresetItem(list, seen, 17034, 10) end -- Maple Seed
		if lvl >= 50 then AddPresetItem(list, seen, 17021, 20) end -- Wild Berries
		if lvl >= 60 then AddPresetItem(list, seen, 17026, 40) end -- Wild Thornroot
		if lvl >= 60 then AddPresetItem(list, seen, 17038, 10) end -- Ironwood Seed
	elseif cf == "ROGUE" then
		if lvl >= 22 then AddPresetItem(list, seen, 5140, 20) end -- Flash Powder
		if lvl >= 34 then AddPresetItem(list, seen, 5530, 10) end -- Blinding Powder
	end

	return list
end

--- Retorna la cantidad de ítems en el catálogo curado.
function ItemCatalog.GetCatalogCount()
	return #CATALOG
end

--- Retorna la cantidad de ítems aprendidos dinámicamente en caché.
function ItemCatalog.GetCacheCount()
	if not (ns.db and type(ns.db.itemCache) == "table") then
		return 0
	end
	local count = 0
	for _ in pairs(ns.db.itemCache) do
		count = count + 1
	end
	return count
end

-- Indexador nativo de Casa de Subastas (WoW: Forever / C_AuctionHouse)
local isIndexingAH = false
local indexCategories = {}
local indexCatPos = 0
local indexPagesFetched = 0
local indexNewCount = 0
local indexTimeoutToken = 0
local pageRetryCount = 0
local currentIndexLabel = "AH"
local pendingNameLearn = {}

local function FireAHUpdated()
	if ns.TriggerCallback then
		ns:TriggerCallback("PREPCHECK_AH_UPDATED")
	end
end

function ItemCatalog.IsIndexingAH()
	return isIndexingAH
end

function ItemCatalog.GetIndexStatus()
	return currentIndexLabel, ItemCatalog.GetCacheCount(), indexNewCount
end

local function BuildIndexCategories()
	local cats = {}
	local itemClass = Enum and Enum.ItemClass
	if itemClass then
		if itemClass.Consumable ~= nil then
			table.insert(cats, { classID = itemClass.Consumable, label = "Consumibles" })
		end
		if itemClass.Tradegoods ~= nil then
			table.insert(cats, { classID = itemClass.Tradegoods, label = "Comercio" })
		end
		if itemClass.Projectile ~= nil then
			table.insert(cats, { classID = itemClass.Projectile, label = "Munición" })
		end
		if itemClass.Miscellaneous ~= nil then
			table.insert(cats, { classID = itemClass.Miscellaneous, label = "Varios" })
		end
	end
	if #cats == 0 then
		cats = {
			{ classID = 0, label = "Consumibles" },
			{ classID = 7, label = "Comercio" },
			{ classID = 6, label = "Munición" },
			{ classID = 15, label = "Varios" },
		}
	end
	return cats
end

local function LearnBrowseEntries(entries, categoryLabel)
	if type(entries) ~= "table" or not ns.db then
		return 0
	end
	ns.db.itemCache = ns.db.itemCache or {}
	local added = 0
	for i = 1, #entries do
		local entry = entries[i]
		local itemKey = entry and entry.itemKey
		local itemID = itemKey and itemKey.itemID
		if itemID and itemID > 0 then
			local alreadyKnown = ns.db.itemCache[itemID] ~= nil
			local name = nil
			if C_AuctionHouse and C_AuctionHouse.GetItemKeyInfo then
				local okInfo, keyInfo = pcall(C_AuctionHouse.GetItemKeyInfo, itemKey)
				if okInfo and type(keyInfo) == "table" and IsValidItemName(keyInfo.itemName) then
					name = keyInfo.itemName
				end
			end
			if not name and ns.Compat and ns.Compat.GetItemDisplayInfo then
				local okName, resName = pcall(ns.Compat.GetItemDisplayInfo, itemID)
				if okName and IsValidItemName(resName) then
					name = resName
				end
			end
			if name then
				local curated = CATALOG_BY_ID[itemID]
				ItemCatalog.LearnItem(itemID, name, curated and curated.cat or categoryLabel or "AH")
				pendingNameLearn[itemID] = nil
				if not alreadyKnown then
					added = added + 1
				end
			elseif not alreadyKnown then
				pendingNameLearn[itemID] = categoryLabel or "AH"
				if C_Item and C_Item.RequestLoadItemDataByID then
					pcall(C_Item.RequestLoadItemDataByID, itemID)
				end
			end
		end
	end
	return added
end

local function ResolvePendingLearnedItem(itemID)
	local id = tonumber(itemID)
	if not (id and pendingNameLearn[id] and ns.db) then
		return
	end
	local label = pendingNameLearn[id]
	local okName, name = false, nil
	if ns.Compat and ns.Compat.GetItemDisplayInfo then
		okName, name = pcall(ns.Compat.GetItemDisplayInfo, id)
	end
	if okName and IsValidItemName(name) then
		ns.db.itemCache = ns.db.itemCache or {}
		local alreadyKnown = ns.db.itemCache[id] ~= nil
		local curated = CATALOG_BY_ID[id]
		ItemCatalog.LearnItem(id, name, curated and curated.cat or label or "AH")
		pendingNameLearn[id] = nil
		if isIndexingAH and not alreadyKnown then
			indexNewCount = indexNewCount + 1
		end
	end
end

local SendNextIndexCategory -- forward declaration

local function FinishAHIndex(cancelled)
	isIndexingAH = false
	indexTimeoutToken = indexTimeoutToken + 1
	pageRetryCount = 0
	FireAHUpdated()
	if cancelled then
		ns:Print("Indexación de AH cancelada.")
	else
		ns:Print(string.format("Indexación de AH completada: %d ítems nuevos (total en caché: %d).", indexNewCount, ItemCatalog.GetCacheCount()))
	end
end

local function StartIndexTimeout(expectedToken)
	if not (C_Timer and C_Timer.After) then
		return
	end
	C_Timer.After(4.0, function()
		if isIndexingAH and indexTimeoutToken == expectedToken then
			ns:Debug("Timeout indexando categoría AH: " .. tostring(currentIndexLabel))
			SendNextIndexCategory()
		end
	end)
end

SendNextIndexCategory = function()
	if not isIndexingAH then
		return
	end
	if not (ns.Auction and ns.Auction.isOpen) or (ns.Compat and ns.Compat.InCombat()) then
		FinishAHIndex(true)
		return
	end

	indexCatPos = indexCatPos + 1
	indexPagesFetched = 0
	pageRetryCount = 0
	local cat = indexCategories[indexCatPos]
	if not cat then
		FinishAHIndex(false)
		return
	end

	currentIndexLabel = cat.label
	indexTimeoutToken = indexTimeoutToken + 1
	local myToken = indexTimeoutToken
	FireAHUpdated()

	local query = {
		searchString = "",
		filters = {},
		itemClassFilters = {
			{ classID = cat.classID },
		},
		sorts = {},
	}
	if Enum and Enum.AuctionHouseSortOrder and Enum.AuctionHouseSortOrder.Name then
		query.sorts = { { sortOrder = Enum.AuctionHouseSortOrder.Name, reverseSort = false } }
	end

	local okSend, errSend = pcall(C_AuctionHouse.SendBrowseQuery, query)
	if not okSend then
		ns:Debug("Error SendBrowseQuery (" .. tostring(cat.label) .. "): " .. tostring(errSend))
		if C_Timer and C_Timer.After then
			C_Timer.After(0.4, SendNextIndexCategory)
		else
			SendNextIndexCategory()
		end
		return
	end
	StartIndexTimeout(myToken)
end

function ItemCatalog.IndexAuctionHouse()
	if ns.Compat and ns.Compat.InCombat() then
		ns:Print("No puedes indexar la AH en combate.")
		return false
	end
	if not (ns.Auction and ns.Auction.isOpen) then
		ns:Print(string.format("Abre la Casa de Subastas para indexar. Ítems actualmente en caché: %d.", ItemCatalog.GetCacheCount()))
		return false
	end
	if not (C_AuctionHouse and C_AuctionHouse.SendBrowseQuery and C_AuctionHouse.GetBrowseResults) then
		ns:Print("Tu cliente usa una API de AH sin SendBrowseQuery. Usa búsqueda/vendedor/bolsas para aprender ítems automáticamente.")
		return false
	end
	if isIndexingAH then
		return false
	end

	indexCategories = BuildIndexCategories()
	indexCatPos = 0
	indexPagesFetched = 0
	indexNewCount = 0
	pageRetryCount = 0
	isIndexingAH = true
	ns:Print("Indexando ítems de WoW: Forever desde la AH (Consumibles, Comercio, Munición, Varios)...")
	SendNextIndexCategory()
	return true
end

function ItemCatalog.CancelAHIndex()
	if not isIndexingAH then
		return
	end
	FinishAHIndex(true)
end

local function RequestNextBrowsePage(myToken)
	if not (isIndexingAH and indexTimeoutToken == myToken) then
		return
	end
	local okMore = pcall(C_AuctionHouse.RequestMoreBrowseResults)
	if not okMore then
		SendNextIndexCategory()
		return
	end
	if C_Timer and C_Timer.After then
		C_Timer.After(2.2, function()
			if isIndexingAH and indexTimeoutToken == myToken then
				if pageRetryCount < 1 then
					pageRetryCount = pageRetryCount + 1
					RequestNextBrowsePage(myToken)
				else
					SendNextIndexCategory()
				end
			end
		end)
	end
end

local function HandleBrowseResults(entries)
	local label = isIndexingAH and currentIndexLabel or "AH"
	local added = LearnBrowseEntries(entries, label)
	if not isIndexingAH then
		return
	end

	indexNewCount = indexNewCount + added
	indexPagesFetched = indexPagesFetched + 1
	pageRetryCount = 0
	indexTimeoutToken = indexTimeoutToken + 1
	local myToken = indexTimeoutToken
	FireAHUpdated()

	local hasFull = true
	if C_AuctionHouse and C_AuctionHouse.HasFullBrowseResults then
		local okFull, resFull = pcall(C_AuctionHouse.HasFullBrowseResults)
		if okFull then
			hasFull = resFull and true or false
		end
	end

	if (not hasFull) and indexPagesFetched < 60 and C_AuctionHouse and C_AuctionHouse.RequestMoreBrowseResults then
		if C_Timer and C_Timer.After then
			C_Timer.After(0.65, function()
				RequestNextBrowsePage(myToken)
			end)
		else
			SendNextIndexCategory()
		end
	else
		if C_Timer and C_Timer.After then
			C_Timer.After(0.5, function()
				if isIndexingAH and indexTimeoutToken == myToken then
					SendNextIndexCategory()
				end
			end)
		else
			SendNextIndexCategory()
		end
	end
end

local scanPending = false

local function ScanBagsForCatalog()
	scanPending = false
	if not (ns.db and ns.Compat) then
		return
	end
	if not (ns.Compat.GetContainerNumSlots and ns.Compat.GetContainerItemInfo and ns.Compat.GetItemDisplayInfo) then
		return
	end

	local maxBag = NUM_BAG_SLOTS or 4
	for bag = 0, maxBag do
		local okSlots, slots = pcall(ns.Compat.GetContainerNumSlots, bag)
		if okSlots and type(slots) == "number" and slots > 0 then
			for slot = 1, slots do
				local okInfo, info = pcall(ns.Compat.GetContainerItemInfo, bag, slot)
				if okInfo and type(info) == "table" and info.itemID then
					local okName, itemName = pcall(ns.Compat.GetItemDisplayInfo, info.itemID)
					if okName and IsValidItemName(itemName) then
						local curated = CATALOG_BY_ID[info.itemID]
						ItemCatalog.LearnItem(info.itemID, itemName, curated and curated.cat or "Visto")
					end
				end
			end
		end
	end
end

if CreateFrame then
	local okFrame, bagFrame = pcall(CreateFrame, "Frame")
	if okFrame and bagFrame then
		pcall(bagFrame.RegisterEvent, bagFrame, "BAG_UPDATE_DELAYED")
		pcall(bagFrame.RegisterEvent, bagFrame, "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
		pcall(bagFrame.RegisterEvent, bagFrame, "AUCTION_HOUSE_BROWSE_RESULTS_ADDED")
		pcall(bagFrame.RegisterEvent, bagFrame, "AUCTION_HOUSE_CLOSED")
		pcall(bagFrame.RegisterEvent, bagFrame, "ITEM_KEY_ITEM_INFO_RECEIVED")
		pcall(bagFrame.RegisterEvent, bagFrame, "GET_ITEM_INFO_RECEIVED")
		pcall(bagFrame.SetScript, bagFrame, "OnEvent", function(_, event, arg1, arg2)
			if event == "BAG_UPDATE_DELAYED" then
				if C_Timer and C_Timer.After then
					if not scanPending then
						scanPending = true
						local okTimer = pcall(C_Timer.After, 1.0, ScanBagsForCatalog)
						if not okTimer then
							scanPending = false
						end
					end
				else
					ScanBagsForCatalog()
				end
			elseif event == "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED" then
				if C_AuctionHouse and C_AuctionHouse.GetBrowseResults then
					local okRes, results = pcall(C_AuctionHouse.GetBrowseResults)
					if okRes and type(results) == "table" then
						HandleBrowseResults(results)
					end
				end
			elseif event == "AUCTION_HOUSE_BROWSE_RESULTS_ADDED" then
				if type(arg1) == "table" then
					HandleBrowseResults(arg1)
				end
			elseif event == "ITEM_KEY_ITEM_INFO_RECEIVED" then
				if arg1 then
					ResolvePendingLearnedItem(arg1)
				end
			elseif event == "GET_ITEM_INFO_RECEIVED" then
				if arg1 and arg2 ~= false then
					ResolvePendingLearnedItem(arg1)
				end
			elseif event == "AUCTION_HOUSE_CLOSED" then
				if isIndexingAH then
					FinishAHIndex(true)
				end
			end
		end)
	end
end
