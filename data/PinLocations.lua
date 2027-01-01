local private = select(2, ...) ---@class PrivateNamespace

local PinLocations = {};
private.PinLocations = PinLocations;

local HBD = LibStub('HereBeDragons-2.0');
local AZEROTH_MAP_ID = 947;

local function CopyTablePartial(tbl)
    local newTbl = {};
    for k, v in next, tbl do
        newTbl[k] = CopyTable(v, true);
    end

    return newTbl;
end

PinLocations.cache = {};

--- @param mapID number
--- @param parentMapID number?
--- @return table<number, WDL_PinInfo>
function PinLocations:GetInfoForMap(mapID, parentMapID)
    if mapID == AZEROTH_MAP_ID then return {}; end -- don't show them on the azeroth map
    self.cache[mapID] = self.cache[mapID] or {};
    parentMapID = parentMapID or -1;
    if self.cache[mapID][parentMapID] then return CopyTablePartial(self.cache[mapID][parentMapID]); end
    self.cache[mapID][parentMapID] = {};

    for _, data in next, self.data do
        local zoneX, zoneY = HBD:GetZoneCoordinatesFromWorld(data.pos1, data.pos0, mapID, false);
        local overrideInfo = self:GetZoneTranslationOverride(data.journalInstanceID, mapID);
        if overrideInfo then
            zoneX, zoneY = overrideInfo.zoneX, overrideInfo.zoneY;
        end
        if zoneX and zoneY then
            local position = CreateVector2D(zoneX, zoneY);
            local continentID = C_Map.GetWorldPosFromMapPos(mapID, position);
            if overrideInfo or continentID == data.continentID then
                data.name = data.name or EJ_GetInstanceInfo(data.journalInstanceID);
                self.cache[mapID][parentMapID][data.areaPoiID] = {
                    areaPoiID = data.areaPoiID,
                    position = position,
                    zonePosition = { mapID = mapID, position = position },
                    name = data.name,
                    description = data.atlasName == "Dungeon" and MAP_LEGEND_DUNGEON or MAP_LEGEND_RAID,
                    atlasName = data.atlasName,
                    journalInstanceID = data.journalInstanceID,
                    faction = data.faction,
                };
            end
        end
    end
    for _, dungeonInfo in next, C_EncounterJournal.GetDungeonEntrancesForMap(mapID) do
        if not self.dataOverrides[dungeonInfo.journalInstanceID] then
            local position = dungeonInfo.position;
            local overrideInfo = self:GetZoneTranslationOverride(dungeonInfo.journalInstanceID, mapID);
            if overrideInfo then
                position:SetXY(overrideInfo.zoneX, overrideInfo.zoneY);
            end
            dungeonInfo.zonePosition = { mapID = mapID, position = position } ---@diagnostic disable-line: inject-field
            self.cache[mapID][parentMapID][dungeonInfo.areaPoiID] = dungeonInfo;
        end
    end
    if parentMapID > -1 then
        local pins = self.cache[mapID][parentMapID];
        for _, pinInfo in next, pins do
            self:ApplyZoneCoordinateTranslation(pinInfo, mapID, parentMapID);
        end
    end

    return CopyTablePartial(self.cache[mapID][parentMapID]);
end

--- @param pinInfo WDL_PinInfo
--- @param mapID number
--- @param parentMapID number
--- @private
function PinLocations:ApplyZoneCoordinateTranslation(pinInfo, mapID, parentMapID)
    local override = self:GetZoneTranslationOverride(pinInfo.journalInstanceID, parentMapID);
    if override then
        pinInfo.position = CreateVector2D(override.zoneX, override.zoneY);

        return;
    end
    pinInfo.position = CreateVector2D(HBD:TranslateZoneCoordinates(pinInfo.position.x, pinInfo.position.y, mapID, parentMapID, false));
end

--- @param journalInstanceID number
--- @param mapID number
--- @return {zoneX: number, zoneY: number}?
--- @private
function PinLocations:GetZoneTranslationOverride(journalInstanceID, mapID)
    if self.mapTranslationOverrides[journalInstanceID] then
        return self.mapTranslationOverrides[journalInstanceID][mapID];
    end
end

--[[
    Overrides map coordinates for certain journalInstanceID's
]]
--- @type table<number, table<number, {zoneX: number, zoneY: number}>> # [journalInstanceID][parentMapID] = positionOverride
--- @private
PinLocations.mapTranslationOverrides = {
    [362] = { -- Throne of Thunder
        [424] = { zoneX = 0.24396495365692, zoneY = 0.090617580118319 }, -- Pandaria continent map
    },
    [745] = { -- Karazhan (raid)
        [13] = { zoneX = 0.4988, zoneY = 0.8470 }, -- Eastern Kingdoms
    },
    [945] = { -- Seat of the Triumvirate
        [619] = { zoneX = 0.8962, zoneY = 0.1209 }, -- Broken Isles
        [905] = { zoneX = 0.5230, zoneY = 0.3592 }, -- Argus
    },
    [946] = { -- Antorus, the Burning Throne
        [619] = { zoneX = 0.8178, zoneY = 0.2006 }, -- Broken Isles
        [905] = { zoneX = 0.3220, zoneY = 0.6268 }, -- Argus
    },
    [1194] = { -- Tazavesh, the Veiled Market
        [2274] = { zoneX = 0.1888, zoneY = 0.2488 }, -- Khaz Algar
    },
    [1179] = { -- The Eternal Palace
        [1355] = { zoneX = 0.5053, zoneY = 0.0993 }, -- Nazjatar
        [875] = { zoneX = 0.8633, zoneY = 0.1133 }, -- Zandalar
        [876] = { zoneX = 0.8722, zoneY = 0.1076 }, -- Kul Tiras
    },
    [1296] = { -- Liberation of Undermine
        [2274] = { zoneX = 0.7988, zoneY = 0.7262 }, -- Khaz Algar
    },
    [1320] = { -- The Venomous Abyss
        [2512] = { zoneX = 0.8888, zoneY = 0.8162 }, -- The Coiled Isle
    },
    [1322] = { -- Altar of Fangs
        [2512] = { zoneX = 0.8894, zoneY = 0.9423 }, -- The Coiled Isle
    },
    [1324] = { -- The Unbinding of Kith'ix
        [2512] = { zoneX = 0.889, zoneY = 0.777 }, -- The Coiled Isle
        [2509] = { zoneX = 0.475, zoneY = 0.042 }, -- Vaults of Atal'Utek
    },
};

--- @private
PinLocations.dataOverrides = {
    [745] = { journalInstanceID = 745, areaPoiID = 6528, atlasName = "Raid", pos0 = -11171, pos1 = -1956, continentID = 0 }, -- Karazhan - move the icon to a more accurate location
    [860] = { journalInstanceID = 860, areaPoiID = 9528, atlasName = "Dungeon", pos0 = -11062, pos1 = -2039, continentID = 0 }, -- Return to Karazhan - missing from data
    [1179] = { journalInstanceID = 1179, areaPoiID = -1, atlasName = "Raid", pos0 = -557, pos1 = 2629, continentID = 1718 }, -- The Eternal Palace - missing from data
};

-- generated from .query/PinLocations.sql
--- @private
PinLocations.data = {
    { journalInstanceID = 63, areaPoiID = 6500, atlasName = "Dungeon", pos0 = -11071, pos1 = 1527.08, continentID = 0 }, -- Deadmines
    { journalInstanceID = 64, areaPoiID = 6725, atlasName = "Dungeon", pos0 = -234.23, pos1 = 1563.2, continentID = 0 }, -- Shadowfang Keep
    { journalInstanceID = 65, areaPoiID = 6684, atlasName = "Dungeon", pos0 = -5592.43, pos1 = 5408.11, continentID = 0 }, -- Throne of the Tides
    { journalInstanceID = 66, areaPoiID = 6662, atlasName = "Dungeon", pos0 = -7570.731, pos1 = -1326.665, continentID = 0 }, -- Blackrock Caverns
    { journalInstanceID = 67, areaPoiID = 6687, atlasName = "Dungeon", pos0 = 1025.97, pos1 = 635.518, continentID = 646 }, -- The Stonecore
    { journalInstanceID = 68, areaPoiID = 6685, atlasName = "Dungeon", pos0 = -11512.4, pos1 = -2309.03, continentID = 1 }, -- The Vortex Pinnacle
    { journalInstanceID = 69, areaPoiID = 6686, atlasName = "Dungeon", pos0 = -10678.4, pos1 = -1306.93, continentID = 1 }, -- Lost City of the Tol'vir
    { journalInstanceID = 70, areaPoiID = 6688, atlasName = "Dungeon", pos0 = -10210.7, pos1 = -1837.76, continentID = 1 }, -- Halls of Origination
    { journalInstanceID = 71, areaPoiID = 6689, atlasName = "Dungeon", pos0 = -4058.27, pos1 = -3449.87, continentID = 0 }, -- Grim Batol
    { journalInstanceID = 72, areaPoiID = 6516, atlasName = "Raid", pos0 = -4893.59, pos1 = -4234.72, continentID = 0 }, -- The Bastion of Twilight
    { journalInstanceID = 73, areaPoiID = 6517, atlasName = "Raid", pos0 = -7539.79, pos1 = -1193.71, continentID = 0 }, -- Blackwing Descent
    { journalInstanceID = 74, areaPoiID = 6515, atlasName = "Raid", pos0 = -11391.785, pos1 = 149.37, continentID = 1 }, -- Throne of the Four Winds
    { journalInstanceID = 75, areaPoiID = 6518, atlasName = "Raid", pos0 = -1204.52, pos1 = 1082.57, continentID = 732 }, -- Baradin Hold
    { journalInstanceID = 76, areaPoiID = 6682, atlasName = "Dungeon", pos0 = -11916.7, pos1 = -1212.5, continentID = 0 }, -- Zul'Gurub
    { journalInstanceID = 77, areaPoiID = 6683, atlasName = "Dungeon", pos0 = 6851.12, pos1 = -7987.93, continentID = 530 }, -- Zul'Aman
    { journalInstanceID = 78, areaPoiID = 6514, atlasName = "Raid", pos0 = 3976.534, pos1 = -2916.099, continentID = 1 }, -- Firelands
    { journalInstanceID = 184, areaPoiID = 6667, atlasName = "Dungeon", pos0 = -8261.13, pos1 = -4452.5, continentID = 1 }, -- End Time
    { journalInstanceID = 185, areaPoiID = 6665, atlasName = "Dungeon", pos0 = -8592.316, pos1 = -3996.594, continentID = 1 }, -- Well of Eternity
    { journalInstanceID = 186, areaPoiID = 6668, atlasName = "Dungeon", pos0 = -8293.65, pos1 = -4600.63, continentID = 1 }, -- Hour of Twilight
    { journalInstanceID = 187, areaPoiID = 6512, atlasName = "Raid", pos0 = -8220.872, pos1 = -4502.542, continentID = 1 }, -- Dragon Soul
    { journalInstanceID = 226, areaPoiID = 6846, atlasName = "Dungeon", pos0 = 1807.854, pos1 = -4405.533, continentID = 1 }, -- Ragefire Chasm
    { journalInstanceID = 227, areaPoiID = 6498, atlasName = "Dungeon", pos0 = 4142.1, pos1 = 883.06, continentID = 1 }, -- Blackfathom Deeps
    { journalInstanceID = 228, areaPoiID = 6499, atlasName = "Dungeon", pos0 = -7178.86, pos1 = -926.035, continentID = 0 }, -- Blackrock Depths
    { journalInstanceID = 229, areaPoiID = 6661, atlasName = "Dungeon", pos0 = -7524.196, pos1 = -1334.521, continentID = 0 }, -- Lower Blackrock Spire
    { journalInstanceID = 231, areaPoiID = 6502, atlasName = "Dungeon", pos0 = -5183.73, pos1 = 599.62, continentID = 0 }, -- Gnomeregan
    { journalInstanceID = 232, areaPoiID = 6503, atlasName = "Dungeon", pos0 = -1422.55, pos1 = 2919.42, continentID = 1 }, -- Maraudon
    { journalInstanceID = 233, areaPoiID = 6728, atlasName = "Dungeon", pos0 = -4651.13, pos1 = -2490.25, continentID = 1 }, -- Razorfen Downs
    { journalInstanceID = 234, areaPoiID = 6727, atlasName = "Dungeon", pos0 = -4464.09, pos1 = -1666.46, continentID = 1 }, -- Razorfen Kraul
    { journalInstanceID = 237, areaPoiID = 6722, atlasName = "Dungeon", pos0 = -10431, pos1 = -3828.88, continentID = 0 }, -- The Temple of Atal'hakkar
    { journalInstanceID = 238, areaPoiID = 6723, atlasName = "Dungeon", pos0 = -8781.1, pos1 = 833.441, continentID = 0 }, -- The Stockade
    { journalInstanceID = 239, areaPoiID = 6721, atlasName = "Dungeon", pos0 = -6088.95, pos1 = -3192.82, continentID = 0 }, -- Uldaman
    { journalInstanceID = 240, areaPoiID = 6720, atlasName = "Dungeon", pos0 = -820.924, pos1 = -2124.55, continentID = 1 }, -- Wailing Caverns
    { journalInstanceID = 241, areaPoiID = 6719, atlasName = "Dungeon", pos0 = -6831.22, pos1 = -2910.63, continentID = 1 }, -- Zul'Farrak
    { journalInstanceID = 246, areaPoiID = 6726, atlasName = "Dungeon", pos0 = 1257.74, pos1 = -2584.35, continentID = 0 }, -- Scholomance
    { journalInstanceID = 247, areaPoiID = 6715, atlasName = "Dungeon", pos0 = -3361.59, pos1 = 5210.65, continentID = 530 }, -- Auchenai Crypts
    { journalInstanceID = 248, areaPoiID = 6709, atlasName = "Dungeon", pos0 = -358.693, pos1 = 3064.7, continentID = 530 }, -- Hellfire Ramparts
    { journalInstanceID = 249, areaPoiID = 6718, atlasName = "Dungeon", pos0 = 12886.9, pos1 = -7330.66, continentID = 530 }, -- Magisters' Terrace
    { journalInstanceID = 249, areaPoiID = 8510, atlasName = "Dungeon", pos0 = 11638.4, pos1 = -4964.13, continentID = 0 }, -- Magisters' Terrace
    { journalInstanceID = 250, areaPoiID = 6716, atlasName = "Dungeon", pos0 = -3090.5, pos1 = 4942.55, continentID = 530 }, -- Mana-Tombs
    { journalInstanceID = 251, areaPoiID = 6666, atlasName = "Dungeon", pos0 = -8322.18, pos1 = -4051.39, continentID = 1 }, -- Old Hillsbrad Foothills
    { journalInstanceID = 252, areaPoiID = 6717, atlasName = "Dungeon", pos0 = -3361.95, pos1 = 4674.96, continentID = 530 }, -- Sethekk Halls
    { journalInstanceID = 253, areaPoiID = 6714, atlasName = "Dungeon", pos0 = -3634.63, pos1 = 4943.43, continentID = 530 }, -- Shadow Labyrinth
    { journalInstanceID = 254, areaPoiID = 6713, atlasName = "Dungeon", pos0 = 3309.93, pos1 = 1337.23, continentID = 530 }, -- The Arcatraz
    { journalInstanceID = 255, areaPoiID = 6664, atlasName = "Dungeon", pos0 = -8775.839, pos1 = -4157.168, continentID = 1 }, -- The Black Morass
    { journalInstanceID = 256, areaPoiID = 6708, atlasName = "Dungeon", pos0 = -302.408, pos1 = 3162.92, continentID = 530 }, -- The Blood Furnace
    { journalInstanceID = 257, areaPoiID = 6711, atlasName = "Dungeon", pos0 = 3409.85, pos1 = 1486.26, continentID = 530 }, -- The Botanica
    { journalInstanceID = 258, areaPoiID = 6712, atlasName = "Dungeon", pos0 = 2867.93, pos1 = 1550.95, continentID = 530 }, -- The Mechanar
    { journalInstanceID = 259, areaPoiID = 6710, atlasName = "Dungeon", pos0 = -306.675, pos1 = 3057.14, continentID = 530 }, -- The Shattered Halls
    { journalInstanceID = 260, areaPoiID = 6705, atlasName = "Dungeon", pos0 = 731.021, pos1 = 7013.75, continentID = 530 }, -- The Slave Pens
    { journalInstanceID = 261, areaPoiID = 6706, atlasName = "Dungeon", pos0 = 817.924, pos1 = 6937.56, continentID = 530 }, -- The Steamvault
    { journalInstanceID = 262, areaPoiID = 6707, atlasName = "Dungeon", pos0 = 781.119, pos1 = 6751.41, continentID = 530 }, -- The Underbog
    { journalInstanceID = 271, areaPoiID = 6704, atlasName = "Dungeon", pos0 = 3642.57, pos1 = 2035.15, continentID = 571 }, -- Ahn'kahet: The Old Kingdom
    { journalInstanceID = 272, areaPoiID = 6703, atlasName = "Dungeon", pos0 = 3675.44, pos1 = 2169.16, continentID = 571 }, -- Azjol-Nerub
    { journalInstanceID = 273, areaPoiID = 6702, atlasName = "Dungeon", pos0 = 4774.61, pos1 = -2032.1, continentID = 571 }, -- Drak'Tharon Keep
    { journalInstanceID = 274, areaPoiID = 6701, atlasName = "Dungeon", pos0 = 6956, pos1 = -4417.14, continentID = 571 }, -- Gundrak
    { journalInstanceID = 275, areaPoiID = 6699, atlasName = "Dungeon", pos0 = 9179.3, pos1 = -1382.14, continentID = 571 }, -- Halls of Lightning
    { journalInstanceID = 276, areaPoiID = 6698, atlasName = "Dungeon", pos0 = 5628.6, pos1 = 1975.29, continentID = 571 }, -- Halls of Reflection
    { journalInstanceID = 277, areaPoiID = 6700, atlasName = "Dungeon", pos0 = 8922.5, pos1 = -974.032, continentID = 571 }, -- Halls of Stone
    { journalInstanceID = 278, areaPoiID = 6697, atlasName = "Dungeon", pos0 = 5593.57, pos1 = 2011.73, continentID = 571 }, -- Pit of Saron
    { journalInstanceID = 279, areaPoiID = 6663, atlasName = "Dungeon", pos0 = -8756.896, pos1 = -4492.588, continentID = 1 }, -- The Culling of Stratholme
    { journalInstanceID = 280, areaPoiID = 6696, atlasName = "Dungeon", pos0 = 5669.83, pos1 = 2004.35, continentID = 571 }, -- The Forge of Souls
    { journalInstanceID = 281, areaPoiID = 6695, atlasName = "Dungeon", pos0 = 3832.27, pos1 = 6922.58, continentID = 571 }, -- The Nexus
    { journalInstanceID = 282, areaPoiID = 6694, atlasName = "Dungeon", pos0 = 3842.4, pos1 = 7037.41, continentID = 571 }, -- The Oculus
    { journalInstanceID = 283, areaPoiID = 6845, atlasName = "Dungeon", pos0 = 5693.415, pos1 = 503.332, continentID = 571 }, -- The Violet Hold
    { journalInstanceID = 284, areaPoiID = 6692, atlasName = "Dungeon", pos0 = 8572.02, pos1 = 792.325, continentID = 571 }, -- Trial of the Champion
    { journalInstanceID = 285, areaPoiID = 6691, atlasName = "Dungeon", pos0 = 1120.77, pos1 = -4897.29, continentID = 571 }, -- Utgarde Keep
    { journalInstanceID = 286, areaPoiID = 6690, atlasName = "Dungeon", pos0 = 1242.39, pos1 = -4857.42, continentID = 571 }, -- Utgarde Pinnacle
    { journalInstanceID = 302, areaPoiID = 6677, atlasName = "Dungeon", pos0 = -712.193, pos1 = 1263.64, continentID = 870 }, -- Stormstout Brewery
    { journalInstanceID = 303, areaPoiID = 6681, atlasName = "Dungeon", pos0 = 692.153, pos1 = 2080.2, continentID = 870 }, -- Gate of the Setting Sun
    { journalInstanceID = 311, areaPoiID = 6496, atlasName = "Dungeon", pos0 = 2865.2, pos1 = -822.243, continentID = 0 }, -- Scarlet Halls
    { journalInstanceID = 312, areaPoiID = 6679, atlasName = "Dungeon", pos0 = 3638.19, pos1 = 2542.12, continentID = 870 }, -- Shado-Pan Monastery
    { journalInstanceID = 313, areaPoiID = 6676, atlasName = "Dungeon", pos0 = 958.832, pos1 = -2470.58, continentID = 870 }, -- Temple of the Jade Serpent
    { journalInstanceID = 316, areaPoiID = 6497, atlasName = "Dungeon", pos0 = 2920.66, pos1 = -799.569, continentID = 0 }, -- Scarlet Monastery
    { journalInstanceID = 317, areaPoiID = 6511, atlasName = "Raid", pos0 = 3984.16, pos1 = 1109.09, continentID = 870 }, -- Mogu'shan Vaults
    { journalInstanceID = 320, areaPoiID = 6509, atlasName = "Raid", pos0 = 955.529, pos1 = -56.073, continentID = 870 }, -- Terrace of Endless Spring
    { journalInstanceID = 321, areaPoiID = 6680, atlasName = "Dungeon", pos0 = 1390.4, pos1 = 439.261, continentID = 870 }, -- Mogu'shan Palace
    { journalInstanceID = 324, areaPoiID = 6678, atlasName = "Dungeon", pos0 = 1436.8, pos1 = 5086.68, continentID = 870 }, -- Siege of Niuzao Temple
    { journalInstanceID = 330, areaPoiID = 6510, atlasName = "Raid", pos0 = 167.673, pos1 = 4056.4, continentID = 870 }, -- Heart of Fear
    { journalInstanceID = 362, areaPoiID = 6508, atlasName = "Raid", pos0 = 7264.847, pos1 = 5014.462, continentID = 1064 }, -- Throne of Thunder
    { journalInstanceID = 369, areaPoiID = 6507, atlasName = "Raid", pos0 = 1230.9, pos1 = 613.852, continentID = 870 }, -- Siege of Orgrimmar
    { journalInstanceID = 385, areaPoiID = 6672, atlasName = "Dungeon", pos0 = 7263.71, pos1 = 4453.39, continentID = 1116 }, -- Bloodmaul Slag Mines
    { journalInstanceID = 457, areaPoiID = 6505, atlasName = "Raid", pos0 = 8107.2, pos1 = 850.103, continentID = 1116 }, -- Blackrock Foundry
    { journalInstanceID = 476, areaPoiID = 6674, atlasName = "Dungeon", pos0 = 25.524, pos1 = 2524.66, continentID = 1116 }, -- Skyreach
    { journalInstanceID = 477, areaPoiID = 6506, atlasName = "Raid", pos0 = 3471.11, pos1 = 7437.35, continentID = 1116 }, -- Highmaul
    { journalInstanceID = 536, areaPoiID = 6670, atlasName = "Dungeon", pos0 = 7860.21, pos1 = 556.242, continentID = 1116 }, -- Grimrail Depot
    { journalInstanceID = 537, areaPoiID = 6675, atlasName = "Dungeon", pos0 = 759.759, pos1 = 134.111, continentID = 1116 }, -- Shadowmoon Burial Grounds
    { journalInstanceID = 547, areaPoiID = 6673, atlasName = "Dungeon", pos0 = 1489.8, pos1 = 3073.14, continentID = 1116 }, -- Auchindoun
    { journalInstanceID = 556, areaPoiID = 6669, atlasName = "Dungeon", pos0 = 7100.98, pos1 = 194.899, continentID = 1116 }, -- The Everbloom
    { journalInstanceID = 558, areaPoiID = 6671, atlasName = "Dungeon", pos0 = 8851.93, pos1 = 1353.11, continentID = 1116 }, -- Iron Docks
    { journalInstanceID = 559, areaPoiID = 6660, atlasName = "Dungeon", pos0 = -7485.54, pos1 = -1324.345, continentID = 0 }, -- Upper Blackrock Spire
    { journalInstanceID = 669, areaPoiID = 6504, atlasName = "Raid", pos0 = 4090.897, pos1 = -757.335, continentID = 1116 }, -- Hellfire Citadel
    { journalInstanceID = 707, areaPoiID = 5092, atlasName = "Dungeon", pos0 = -1802.33, pos1 = 6663.9, continentID = 1220 }, -- Vault of the Wardens
    { journalInstanceID = 716, areaPoiID = 5091, atlasName = "Dungeon", pos0 = -0.269, pos1 = 5800.76, continentID = 1220 }, -- Eye of Azshara
    { journalInstanceID = 721, areaPoiID = 5096, atlasName = "Dungeon", pos0 = 2449.693, pos1 = 818.153, continentID = 1220 }, -- Halls of Valor
    { journalInstanceID = 726, areaPoiID = 5099, atlasName = "Dungeon", pos0 = 1168.83, pos1 = 4372.7, continentID = 1220 }, -- The Arcway
    { journalInstanceID = 727, areaPoiID = 5097, atlasName = "Dungeon", pos0 = 3419.009, pos1 = 1988.635, continentID = 1220 }, -- Maw of Souls
    { journalInstanceID = 740, areaPoiID = 5093, atlasName = "Dungeon", pos0 = 3116.42, pos1 = 7555.51, continentID = 1220 }, -- Black Rook Hold
    { journalInstanceID = 741, areaPoiID = 6535, atlasName = "Raid", pos0 = -7498.656, pos1 = -1036.151, continentID = 0 }, -- Molten Core
    { journalInstanceID = 742, areaPoiID = 6536, atlasName = "Raid", pos0 = -7664.781, pos1 = -1217.352, continentID = 0 }, -- Blackwing Lair
    { journalInstanceID = 743, areaPoiID = 6538, atlasName = "Raid", pos0 = -8417.66, pos1 = 1504.38, continentID = 1 }, -- Ruins of Ahn'Qiraj
    { journalInstanceID = 744, areaPoiID = 6537, atlasName = "Raid", pos0 = -8235.22, pos1 = 1996.34, continentID = 1 }, -- Temple of Ahn'Qiraj
    { journalInstanceID = 745, areaPoiID = 6528, atlasName = "Raid", pos0 = -11115.1, pos1 = -2008, continentID = 0 }, -- Karazhan
    { journalInstanceID = 746, areaPoiID = 6529, atlasName = "Raid", pos0 = 3535.18, pos1 = 5098.8, continentID = 530 }, -- Gruul's Lair
    { journalInstanceID = 747, areaPoiID = 6531, atlasName = "Raid", pos0 = -338.294, pos1 = 3134.06, continentID = 530 }, -- Magtheridon's Lair
    { journalInstanceID = 748, areaPoiID = 6530, atlasName = "Raid", pos0 = 812.832, pos1 = 6865.65, continentID = 530 }, -- Serpentshrine Cavern
    { journalInstanceID = 749, areaPoiID = 6534, atlasName = "Raid", pos0 = 3087.93, pos1 = 1380.17, continentID = 530 }, -- The Eye
    { journalInstanceID = 750, areaPoiID = 6513, atlasName = "Raid", pos0 = -8185.11, pos1 = -4224.69, continentID = 1 }, -- The Battle for Mount Hyjal
    { journalInstanceID = 751, areaPoiID = 6532, atlasName = "Raid", pos0 = -3644.99, pos1 = 316.818, continentID = 530 }, -- Black Temple
    { journalInstanceID = 752, areaPoiID = 6533, atlasName = "Raid", pos0 = 12556.9, pos1 = -6774.73, continentID = 530 }, -- Sunwell Plateau
    { journalInstanceID = 753, areaPoiID = 6526, atlasName = "Raid", pos0 = 5484.91, pos1 = 2840.3, continentID = 571 }, -- Vault of Archavon
    { journalInstanceID = 754, areaPoiID = 6524, atlasName = "Raid", pos0 = 3667.73, pos1 = -1271.57, continentID = 571 }, -- Naxxramas
    { journalInstanceID = 755, areaPoiID = 6520, atlasName = "Raid", pos0 = 3442.75, pos1 = 261.04, continentID = 571 }, -- The Obsidian Sanctum
    { journalInstanceID = 756, areaPoiID = 6525, atlasName = "Raid", pos0 = 3870.26, pos1 = 6984.23, continentID = 571 }, -- The Eye of Eternity
    { journalInstanceID = 757, areaPoiID = 6522, atlasName = "Raid", pos0 = 8515.35, pos1 = 730.17, continentID = 571 }, -- Trial of the Crusader
    { journalInstanceID = 758, areaPoiID = 6521, atlasName = "Raid", pos0 = 5785.58, pos1 = 2069.73, continentID = 571 }, -- Icecrown Citadel
    { journalInstanceID = 759, areaPoiID = 6523, atlasName = "Raid", pos0 = 9353.97, pos1 = -1115.03, continentID = 571 }, -- Ulduar
    { journalInstanceID = 760, areaPoiID = 6527, atlasName = "Raid", pos0 = -4691.13, pos1 = -3716.3, continentID = 1 }, -- Onyxia's Lair
    { journalInstanceID = 761, areaPoiID = 6519, atlasName = "Raid", pos0 = 3608.34, pos1 = 186.464, continentID = 571 }, -- The Ruby Sanctum
    { journalInstanceID = 762, areaPoiID = 5094, atlasName = "Dungeon", pos0 = 3812.909, pos1 = 6347.589, continentID = 1220 }, -- Darkheart Thicket
    { journalInstanceID = 767, areaPoiID = 5103, atlasName = "Dungeon", pos0 = 3732.354, pos1 = 4184.588, continentID = 1220 }, -- Neltharion's Lair
    { journalInstanceID = 768, areaPoiID = 5095, atlasName = "Raid", pos0 = 3588.275, pos1 = 6483.405, continentID = 1220 }, -- The Emerald Nightmare
    { journalInstanceID = 777, areaPoiID = 5098, atlasName = "Dungeon", pos0 = -953.057, pos1 = 4333.46, continentID = 1220 }, -- Assault on Violet Hold
    { journalInstanceID = 786, areaPoiID = 5101, atlasName = "Raid", pos0 = 1324.745, pos1 = 4230.587, continentID = 1220 }, -- The Nighthold
    { journalInstanceID = 800, areaPoiID = 5100, atlasName = "Dungeon", pos0 = 1019.8, pos1 = 3839.74, continentID = 1220 }, -- Court of Stars
    { journalInstanceID = 861, areaPoiID = 5164, atlasName = "Raid", pos0 = 2360.089, pos1 = 906.562, continentID = 1220 }, -- Trial of Valor
    { journalInstanceID = 875, areaPoiID = 5250, atlasName = "Raid", pos0 = -552.58, pos1 = 2452.31, continentID = 1220 }, -- Tomb of Sargeras
    { journalInstanceID = 900, areaPoiID = 5251, atlasName = "Dungeon", pos0 = -434.194, pos1 = 2421.158, continentID = 1220 }, -- Cathedral of Eternal Night
    { journalInstanceID = 945, areaPoiID = 5327, atlasName = "Dungeon", pos0 = 5392.79, pos1 = 10823.6, continentID = 1669 }, -- Seat of the Triumvirate
    { journalInstanceID = 946, areaPoiID = 5440, atlasName = "Raid", pos0 = -3206.96, pos1 = 9415.294, continentID = 1669 }, -- Antorus, the Burning Throne
    { journalInstanceID = 968, areaPoiID = 5838, atlasName = "Dungeon", pos0 = -848.491, pos1 = 2025.188, continentID = 1642 }, -- Atal'Dazar
    { journalInstanceID = 1001, areaPoiID = 5834, atlasName = "Dungeon", pos0 = -1582.696, pos1 = -1284.941, continentID = 1643 }, -- Freehold
    { journalInstanceID = 1002, areaPoiID = 5831, atlasName = "Dungeon", pos0 = 27.363, pos1 = -2655.09, continentID = 1643 }, -- Tol Dagor
    { journalInstanceID = 1012, areaPoiID = 5836, atlasName = "Dungeon", pos0 = -1996.811, pos1 = 961.498, continentID = 1642, faction = "Horde" }, -- The MOTHERLODE!!
    { journalInstanceID = 1012, areaPoiID = 5837, atlasName = "Dungeon", pos0 = -2657.354, pos1 = 2383.646, continentID = 1642, faction = "Alliance" }, -- The MOTHERLODE!!
    { journalInstanceID = 1021, areaPoiID = 5832, atlasName = "Dungeon", pos0 = 784.932, pos1 = 3372.312, continentID = 1643 }, -- Waycrest Manor
    { journalInstanceID = 1022, areaPoiID = 5841, atlasName = "Dungeon", pos0 = 1263.05, pos1 = 753.741, continentID = 1642 }, -- The Underrot
    { journalInstanceID = 1023, areaPoiID = 5830, atlasName = "Dungeon", pos0 = -211.116, pos1 = -1560.83, continentID = 1643, faction = "Horde" }, -- Siege of Boralus
    { journalInstanceID = 1023, areaPoiID = 5833, atlasName = "Dungeon", pos0 = 1099.665, pos1 = -622.724, continentID = 1643, faction = "Alliance" }, -- Siege of Boralus
    { journalInstanceID = 1030, areaPoiID = 5840, atlasName = "Dungeon", pos0 = 3180.891, pos1 = 3152.079, continentID = 1642 }, -- Temple of Sethraliss
    { journalInstanceID = 1031, areaPoiID = 5842, atlasName = "Raid", pos0 = 1320.057, pos1 = 601.896, continentID = 1642 }, -- Uldir
    { journalInstanceID = 1036, areaPoiID = 5835, atlasName = "Dungeon", pos0 = 4154.922, pos1 = -1118.156, continentID = 1643 }, -- Shrine of the Storm
    { journalInstanceID = 1041, areaPoiID = 5839, atlasName = "Dungeon", pos0 = -848.259, pos1 = 2528.388, continentID = 1642 }, -- Kings' Rest
    { journalInstanceID = 1176, areaPoiID = 6012, atlasName = "Raid", pos0 = -309.882, pos1 = 1117.42, continentID = 1642, faction = "Horde" }, -- Battle of Dazar'alor
    { journalInstanceID = 1176, areaPoiID = 6013, atlasName = "Raid", pos0 = 908.134, pos1 = -530.21, continentID = 1643, faction = "Alliance" }, -- Battle of Dazar'alor
    { journalInstanceID = 1177, areaPoiID = 6116, atlasName = "Raid", pos0 = 3386.623, pos1 = -1419.186, continentID = 1643 }, -- Crucible of Storms
    { journalInstanceID = 1178, areaPoiID = 6129, atlasName = "Dungeon", pos0 = 3112.61, pos1 = 4915.9, continentID = 1643 }, -- Operation: Mechagon
    { journalInstanceID = 1180, areaPoiID = 6539, atlasName = "Raid", pos0 = 1140.58, pos1 = 1465.63, continentID = 870 }, -- Ny'alotha, the Waking City
    { journalInstanceID = 1180, areaPoiID = 6540, atlasName = "Raid", pos0 = -9844.04, pos1 = -976.202, continentID = 1 }, -- Ny'alotha, the Waking City
    { journalInstanceID = 1182, areaPoiID = 6582, atlasName = "Dungeon", pos0 = -3317.149, pos1 = -4098.309, continentID = 2222 }, -- The Necrotic Wake
    { journalInstanceID = 1183, areaPoiID = 6585, atlasName = "Dungeon", pos0 = 2085.924, pos1 = -3115.113, continentID = 2222 }, -- Plaguefall
    { journalInstanceID = 1184, areaPoiID = 6586, atlasName = "Dungeon", pos0 = -6935.446, pos1 = 1785.009, continentID = 2222 }, -- Mists of Tirna Scithe
    { journalInstanceID = 1185, areaPoiID = 6588, atlasName = "Dungeon", pos0 = -2185.12, pos1 = 5000.87, continentID = 2222 }, -- Halls of Atonement
    { journalInstanceID = 1186, areaPoiID = 6583, atlasName = "Dungeon", pos0 = -2132.804, pos1 = -5325.686, continentID = 2222 }, -- Spires of Ascension
    { journalInstanceID = 1187, areaPoiID = 6584, atlasName = "Dungeon", pos0 = 2594.18, pos1 = -2718.95, continentID = 2222 }, -- Theater of Pain
    { journalInstanceID = 1188, areaPoiID = 6587, atlasName = "Dungeon", pos0 = -7529.19, pos1 = -583.578, continentID = 2222 }, -- De Other Side
    { journalInstanceID = 1189, areaPoiID = 6589, atlasName = "Dungeon", pos0 = -1473.9, pos1 = 6542.78, continentID = 2222 }, -- Sanguine Depths
    { journalInstanceID = 1190, areaPoiID = 6590, atlasName = "Raid", pos0 = -1900.55, pos1 = 6804.51, continentID = 2222 }, -- Castle Nathria
    { journalInstanceID = 1193, areaPoiID = 6994, atlasName = "Raid", pos0 = 4849.502, pos1 = 5779.506, continentID = 2222 }, -- Sanctum of Domination
    { journalInstanceID = 1194, areaPoiID = 8374, atlasName = "Dungeon", pos0 = -657.524, pos1 = -23.342, continentID = 2738 }, -- Tazavesh, the Veiled Market
    { journalInstanceID = 1195, areaPoiID = 7021, atlasName = "Raid", pos0 = -3829.78, pos1 = -1532.21, continentID = 2374 }, -- Sepulcher of the First Ones
    { journalInstanceID = 1196, areaPoiID = 7209, atlasName = "Dungeon", pos0 = -4472.92, pos1 = 4239.95, continentID = 2444 }, -- Brackenhide Hollow
    { journalInstanceID = 1197, areaPoiID = 7216, atlasName = "Dungeon", pos0 = -6064.9, pos1 = -3164.91, continentID = 0 }, -- Uldaman: Legacy of Tyr
    { journalInstanceID = 1198, areaPoiID = 7215, atlasName = "Dungeon", pos0 = -546.516, pos1 = 2212.54, continentID = 2444 }, -- The Nokhud Offensive
    { journalInstanceID = 1199, areaPoiID = 7211, atlasName = "Dungeon", pos0 = 2376.7, pos1 = 2603.48, continentID = 2444 }, -- Neltharus
    { journalInstanceID = 1200, areaPoiID = 7048, atlasName = "Raid", pos0 = 486.028, pos1 = -4459.866, continentID = 2444 }, -- Vault of the Incarnates
    { journalInstanceID = 1201, areaPoiID = 7213, atlasName = "Dungeon", pos0 = 1347.5, pos1 = -2781.46, continentID = 2444 }, -- Algeth'ar Academy
    { journalInstanceID = 1202, areaPoiID = 7212, atlasName = "Dungeon", pos0 = 1344.28, pos1 = -139.057, continentID = 2444 }, -- Ruby Life Pools
    { journalInstanceID = 1203, areaPoiID = 7214, atlasName = "Dungeon", pos0 = -5615.5, pos1 = 1258.95, continentID = 2444 }, -- The Azure Vault
    { journalInstanceID = 1204, areaPoiID = 7210, atlasName = "Dungeon", pos0 = 117.317, pos1 = -2876.43, continentID = 2444 }, -- Halls of Infusion
    { journalInstanceID = 1207, areaPoiID = 7631, atlasName = "Raid", pos0 = -153.21, pos1 = 8849.328, continentID = 2548 }, -- Amirdrassil, the Dream's Hope
    { journalInstanceID = 1208, areaPoiID = 7491, atlasName = "Raid", pos0 = 1751.89, pos1 = 2548.79, continentID = 2454 }, -- Aberrus, the Shadowed Crucible
    { journalInstanceID = 1209, areaPoiID = 7525, atlasName = "Dungeon", pos0 = -1495.03, pos1 = -3071.85, continentID = 2444 }, -- Dawn of the Infinite
    { journalInstanceID = 1210, areaPoiID = 7821, atlasName = "Dungeon", pos0 = 2790.93, pos1 = -3651.12, continentID = 2601 }, -- Darkflame Cleft
    { journalInstanceID = 1267, areaPoiID = 7858, atlasName = "Dungeon", pos0 = 2209.55, pos1 = 968.243, continentID = 2601 }, -- Priory of the Sacred Flame
    { journalInstanceID = 1268, areaPoiID = 7655, atlasName = "Dungeon", pos0 = 2800.81, pos1 = -2203.08, continentID = 2552 }, -- The Rookery
    { journalInstanceID = 1269, areaPoiID = 7820, atlasName = "Dungeon", pos0 = 3419.2, pos1 = -2730.84, continentID = 2601 }, -- The Stonevault
    { journalInstanceID = 1270, areaPoiID = 7892, atlasName = "Dungeon", pos0 = 1446.1, pos1 = -159.276, continentID = 2601 }, -- The Dawnbreaker
    { journalInstanceID = 1271, areaPoiID = 7545, atlasName = "Dungeon", pos0 = -2166.22, pos1 = -935.373, continentID = 2601 }, -- Ara-Kara, City of Echoes
    { journalInstanceID = 1272, areaPoiID = 7857, atlasName = "Dungeon", pos0 = 2646.96, pos1 = -4881.93, continentID = 2552 }, -- Cinderbrew Meadery
    { journalInstanceID = 1273, areaPoiID = 7546, atlasName = "Raid", pos0 = -2592.2, pos1 = -524.441, continentID = 2601 }, -- Nerub-ar Palace
    { journalInstanceID = 1274, areaPoiID = 7548, atlasName = "Dungeon", pos0 = -1623.54, pos1 = -743.474, continentID = 2601 }, -- City of Threads
    { journalInstanceID = 1296, areaPoiID = 8240, atlasName = "Raid", pos0 = 30.285, pos1 = 563.927, continentID = 2706 }, -- Liberation of Undermine
    { journalInstanceID = 1298, areaPoiID = 8162, atlasName = "Dungeon", pos0 = 1931.68, pos1 = -2686.12, continentID = 2601 }, -- Operation: Floodgate
    { journalInstanceID = 1299, areaPoiID = 8386, atlasName = "Dungeon", pos0 = 5216.63, pos1 = -3194, continentID = 0 }, -- Windrunner Spire
    { journalInstanceID = 1300, areaPoiID = 6718, atlasName = "Dungeon", pos0 = 12886.9, pos1 = -7330.66, continentID = 530 }, -- Magisters' Terrace
    { journalInstanceID = 1300, areaPoiID = 8510, atlasName = "Dungeon", pos0 = 11638.4, pos1 = -4964.13, continentID = 0 }, -- Magisters' Terrace
    { journalInstanceID = 1301, areaPoiID = 6499, atlasName = "Dungeon", pos0 = -7178.86, pos1 = -926.035, continentID = 0 }, -- Blackrock Depths
    { journalInstanceID = 1302, areaPoiID = 8363, atlasName = "Raid", pos0 = 2027.53, pos1 = 1789.5, continentID = 2738 }, -- Manaforge Omega
    { journalInstanceID = 1303, areaPoiID = 8321, atlasName = "Dungeon", pos0 = -558.293, pos1 = -160.969, continentID = 2738 }, -- Eco-Dome Al'dani
    { journalInstanceID = 1304, areaPoiID = 8217, atlasName = "Dungeon", pos0 = 8630.8, pos1 = -4941.21, continentID = 0 }, -- Murder Row
    { journalInstanceID = 1305, areaPoiID = 8256, atlasName = "Raid", pos0 = -822.67, pos1 = -1991.44, continentID = 2694 }, -- Sporefall
    { journalInstanceID = 1308, areaPoiID = 8271, atlasName = "Raid", pos0 = 10147, pos1 = -4616.85, continentID = 0 }, -- March on Quel'Danas
    { journalInstanceID = 1309, areaPoiID = 8481, atlasName = "Dungeon", pos0 = -1412.68, pos1 = 1574.84, continentID = 2694 }, -- The Blinding Vale
    { journalInstanceID = 1311, areaPoiID = 8472, atlasName = "Dungeon", pos0 = 3257.98, pos1 = -6311.62, continentID = 0 }, -- Den of Nalorakk
    { journalInstanceID = 1313, areaPoiID = 8647, atlasName = "Dungeon", pos0 = 4385.06, pos1 = -451.663, continentID = 2771 }, -- Voidscar Arena
    { journalInstanceID = 1314, areaPoiID = 8482, atlasName = "Raid", pos0 = -647.703, pos1 = -1069.34, continentID = 2694 }, -- The Dreamrift
    { journalInstanceID = 1315, areaPoiID = 8480, atlasName = "Dungeon", pos0 = 5942.84, pos1 = -7565.14, continentID = 0 }, -- Maisara Caverns
    { journalInstanceID = 1316, areaPoiID = 8644, atlasName = "Dungeon", pos0 = 1466.65, pos1 = -1805.78, continentID = 2771 }, -- Nexus-Point Xenas
    { journalInstanceID = 1320, areaPoiID = 8930, atlasName = "Raid", pos0 = 5778.25, pos1 = -10400, continentID = 2916 }, -- The Venomous Abyss
    { journalInstanceID = 1322, areaPoiID = 8931, atlasName = "Dungeon", pos0 = 4914.45, pos1 = -10400.2, continentID = 2916 }, -- Altar of Fangs
    { journalInstanceID = 1324, areaPoiID = 9031, atlasName = "Raid", pos0 = 6380.187, pos1 = -10511, continentID = 2916 }, -- The Unbinding of Kith'ix
    { journalInstanceID = 1327, areaPoiID = 8815, atlasName = "Raid", pos0 = 2975.63, pos1 = 1706.08, continentID = 2985 }, -- The Worldcore
    { journalInstanceID = 1329, areaPoiID = 8814, atlasName = "Dungeon", pos0 = 889.475, pos1 = 328.361, continentID = 2985 }, -- Thraegar's Stand
};

for k, v in pairs(PinLocations.dataOverrides) do
    table.insert(PinLocations.data, v)
end
