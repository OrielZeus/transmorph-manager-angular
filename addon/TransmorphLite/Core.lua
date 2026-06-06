TransmorphLiteDB = TransmorphLiteDB or {
  profiles = {},
  playerProfile = nil
}

local addon = {}
local slotOrder = {
  "head", "shoulder", "back", "chest", "shirt", "tabard", "wrist",
  "hands", "waist", "legs", "feet", "main", "off", "ranged"
}
local slotAliases = {
  cabeza = "head",
  casco = "head",
  hombros = "shoulder",
  espalda = "back",
  pecho = "chest",
  camisa = "shirt",
  tabardo = "tabard",
  munecas = "wrist",
  manos = "hands",
  cintura = "waist",
  piernas = "legs",
  pies = "feet",
  arma = "main",
  main = "main",
  principal = "main",
  off = "off",
  escudo = "off",
  distancia = "ranged",
  ranged = "ranged"
}
local validSlots = {}
for _, slot in ipairs(slotOrder) do
  validSlots[slot] = true
end

local function Print(message)
  DEFAULT_CHAT_FRAME:AddMessage("|cffffd34aTransmorphLite:|r " .. tostring(message))
end

local function Split(input, separator)
  local parts = {}
  local pattern = "(.-)" .. separator
  string.gsub((input or "") .. separator, pattern, function(value)
    table.insert(parts, value)
  end)
  return parts
end

local function EmptySlots()
  local slots = {}
  for _, slot in ipairs(slotOrder) do
    slots[slot] = ""
  end
  return slots
end

local function NormalizeSlot(slot)
  slot = string.lower(slot or "")
  return slotAliases[slot] or slot
end

local function ItemLink(itemId)
  if not itemId or itemId == "" then
    return nil
  end
  return "item:" .. tostring(itemId) .. ":0:0:0:0:0:0:0"
end

local function TryDressItem(itemId)
  local link = ItemLink(itemId)
  if not link then
    return
  end

  if DressUpItemLink then
    DressUpItemLink(link)
  elseif DressUpFrame and DressUpModel and DressUpModel.TryOn then
    ShowUIPanel(DressUpFrame)
    DressUpModel:TryOn(link)
  else
    Print("Este cliente no expone el probador por addon.")
  end
end

local function CurrentProfileName()
  return UnitName("player") or "Player"
end

function addon:GetPlayerProfile()
  if not TransmorphLiteDB.playerProfile then
    TransmorphLiteDB.playerProfile = {
      name = CurrentProfileName(),
      className = select(2, UnitClass("player")),
      faction = UnitFactionGroup("player"),
      race = select(2, UnitRace("player")),
      gender = UnitSex("player") == 3 and "Female" or "Male",
      slots = EmptySlots()
    }
  end
  TransmorphLiteDB.playerProfile.name = CurrentProfileName()
  return TransmorphLiteDB.playerProfile
end

function addon:Export(profile)
  local output = {
    "TM2",
    profile.name or "",
    profile.className or "",
    profile.faction or "",
    profile.race or "",
    profile.gender or ""
  }
  for _, slot in ipairs(slotOrder) do
    table.insert(output, tostring((profile.slots and profile.slots[slot]) or ""))
  end
  return table.concat(output, ":")
end

function addon:Import(code)
  local parts = Split(code, ":")
  if parts[1] ~= "TM1" and parts[1] ~= "TM2" then
    Print("Codigo invalido.")
    return
  end

  local name = parts[2]
  local slots

  if parts[1] == "TM2" then
    if #parts < 20 then
      Print("Codigo TM2 incompleto.")
      return
    end
    slots = {
      head = parts[7],
      shoulder = parts[8],
      back = parts[9],
      chest = parts[10],
      shirt = parts[11],
      tabard = parts[12],
      wrist = parts[13],
      hands = parts[14],
      waist = parts[15],
      legs = parts[16],
      feet = parts[17],
      main = parts[18],
      off = parts[19],
      ranged = parts[20]
    }
  else
    if #parts < 15 then
      Print("Codigo TM1 incompleto.")
      return
    end
    slots = {
      head = parts[7],
      shoulder = parts[8],
      chest = parts[9],
      hands = parts[10],
      legs = parts[11],
      feet = parts[12],
      tabard = parts[13],
      main = parts[14],
      off = parts[15]
    }
  end

  TransmorphLiteDB.profiles[name] = {
    name = name,
    className = parts[3],
    faction = parts[4],
    race = parts[5],
    gender = parts[6],
    slots = slots
  }

  Print("Perfil importado para " .. name .. ".")
end

function addon:SetSlot(slot, itemId)
  slot = NormalizeSlot(slot)
  itemId = tostring(itemId or "")
  if not validSlots[slot] then
    Print("Slot invalido. Ejemplos: cabeza, hombros, pecho, manos, piernas, pies, main, off.")
    return
  end
  if itemId == "" or not tonumber(itemId) then
    Print("ItemID invalido. Ejemplo: /tm set main 36942")
    return
  end

  local profile = self:GetPlayerProfile()
  profile.slots[slot] = itemId
  Print("Guardado " .. slot .. " = item " .. itemId .. " para " .. profile.name .. ".")
  TryDressItem(itemId)
end

function addon:Show(profileName)
  local profile = nil
  if profileName and profileName ~= "" then
    profile = TransmorphLiteDB.profiles[profileName]
    if not profile then
      Print("No existe perfil: " .. profileName)
      return
    end
  else
    profile = self:GetPlayerProfile()
  end

  if DressUpFrame and DressUpModel then
    ShowUIPanel(DressUpFrame)
    if DressUpModel.SetUnit then
      DressUpModel:SetUnit("player")
    end
    if DressUpModel.Undress then
      DressUpModel:Undress()
    end
  end

  for _, slot in ipairs(slotOrder) do
    if profile.slots and profile.slots[slot] and profile.slots[slot] ~= "" then
      TryDressItem(profile.slots[slot])
    end
  end
  Print("Mostrando probador para " .. tostring(profile.name) .. ".")
end

function addon:ShowCode()
  local code = self:Export(self:GetPlayerProfile())
  Print(code)
end

function addon:TryItem(itemId)
  if not tonumber(itemId or "") then
    Print("ItemID invalido. Ejemplo: /tm item 36942")
    return
  end
  TryDressItem(itemId)
end

function addon:Equipped()
  local slots = {
    { "main", 16 },
    { "off", 17 },
    { "ranged", 18 },
    { "head", 1 },
    { "shoulder", 3 },
    { "chest", 5 },
    { "hands", 10 },
    { "waist", 6 },
    { "legs", 7 },
    { "feet", 8 },
    { "wrist", 9 },
    { "back", 15 },
    { "tabard", 19 }
  }
  Print("Items equipados:")
  for _, data in ipairs(slots) do
    local name = data[1]
    local inventorySlot = data[2]
    local link = GetInventoryItemLink("player", inventorySlot)
    if link then
      local itemId = string.match(link, "item:(%d+):")
      Print(name .. " = " .. tostring(itemId) .. " " .. link)
    end
  end
end

function addon:List()
  Print("Perfiles guardados:")
  for name, profile in pairs(TransmorphLiteDB.profiles) do
    Print("- " .. name .. " (" .. tostring(profile.className) .. ")")
  end
end

SLASH_TRANSMORPHLITE1 = "/tm"
SlashCmdList["TRANSMORPHLITE"] = function(message)
  local command, rest = string.match(message or "", "^(%S*)%s*(.-)$")
  command = string.lower(command or "")

  if command == "import" then
    addon:Import(rest)
  elseif command == "set" then
    local slot, itemId = string.match(rest or "", "^(%S+)%s+(%S+)$")
    addon:SetSlot(slot, itemId)
  elseif command == "item" or command == "dress" then
    addon:TryItem(rest)
  elseif command == "show" then
    addon:Show(rest)
  elseif command == "code" or command == "export" then
    addon:ShowCode()
  elseif command == "equipped" or command == "ids" then
    addon:Equipped()
  elseif command == "list" then
    addon:List()
  else
    Print("Comandos:")
    Print("/tm item ITEMID - probar item en el vestidor")
    Print("/tm set SLOT ITEMID - guardar item en tu perfil")
    Print("/tm show - abrir tu perfil en el vestidor")
    Print("/tm code - mostrar tu codigo TM2")
    Print("/tm ids - mostrar IDs reales equipados")
    Print("/tm import CODIGO, /tm show Nombre, /tm list")
  end
end

Print("Cargado. Usa /tm item ITEMID, /tm set main ITEMID, /tm show, /tm code.")
