<#
================================================================================
  WDA Decompiler  (T4C / The 4th Coming server world data)
================================================================================
  Decrypts (XOR) and decompiles a .WDA file into a readable text dump.

  This is a faithful 1:1 port of the server's own loader (CWDAUtils in
  Exe Server/NMWda/WDAUtils.cpp). The binary format is purely sequential:
  sections are read one after another with no offset table, so every section
  must be parsed in order:

     [5-byte header] -> Spells -> Maps -> Items(+ItemPods) -> Creatures
     -> Hives(=creature groups) -> AreaLinks -> Clans -> QuestFlags
     -> [misc byte] -> AppearanceItem, AppearanceMonster, ItemLocation,
                       SpellIcon, VisualEffect

  Usage:
     pwsh -File wda-decompile.ps1 <file.wda> [-Filter <text>] [-Out <file.txt>]
     pwsh -File wda-decompile.ps1 <file.wda> -Crypt auto|on|off

  -Filter  : only dump creatures/items/spells/hives whose name contains <text>
             (e.g. -Filter Griroesh). Maps/links/clans are always summarised.
  -Crypt   : auto (default, tries both), on (force XOR), off (already decrypted)
  -Out     : output text file (default: <input>.decompiled.txt)
================================================================================
#>
[CmdletBinding()]
param(
    [Parameter(Position = 0, Mandatory = $true)]
    [string]$Path,
    [string]$Filter = '',
    [ValidateSet('auto', 'on', 'off')]
    [string]$Crypt = 'auto',
    [string]$Out = ''
)

$ErrorActionPreference = 'Stop'
# Force '.' as decimal separator (independent of regional settings)
[System.Threading.Thread]::CurrentThread.CurrentCulture = [System.Globalization.CultureInfo]::InvariantCulture
$INV = [System.Globalization.CultureInfo]::InvariantCulture
function Fmt6($d) { return ([double]$d).ToString('0.000000', $INV) }
function Fmt2($d) { return ([double]$d).ToString('0.00', $INV) }

# --- XOR key (3419 bytes embedded; engine uses key[i % 3418]) ------------------
$KeyB64 = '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'
$KEY = [Convert]::FromBase64String($KeyB64)
$KEYLEN = 3418   # engine: WDA_key[i % 3418]

# --- helpers ------------------------------------------------------------------
function Decrypt-Bytes([byte[]]$data) {
    $out = New-Object byte[] $data.Length
    for ($i = 0; $i -lt $data.Length; $i++) {
        $out[$i] = $data[$i] -bxor $KEY[$i % $KEYLEN]
    }
    return , $out
}

# Reader state (script-scoped)
$script:buf = $null
$script:pos = 0
$enc1252 = [System.Text.Encoding]::GetEncoding(1252)

$MAXCOUNT = 5000000   # sanity guard against misaligned reads

function Need([int]$n) {
    if ($script:pos + $n -gt $script:buf.Length) {
        throw "out of bounds (need $n at pos $($script:pos), len $($script:buf.Length))"
    }
}
function RDdword { Need 4; $v = [BitConverter]::ToUInt32($script:buf, $script:pos); $script:pos += 4; return $v }
function RDword  { Need 2; $v = [BitConverter]::ToUInt16($script:buf, $script:pos); $script:pos += 2; return $v }
function RDbyte  { Need 1; $v = $script:buf[$script:pos];                           $script:pos += 1; return $v }
function RDlong  { Need 4; $v = [BitConverter]::ToInt32($script:buf, $script:pos);  $script:pos += 4; return $v }
function RDshort { Need 2; $v = [BitConverter]::ToInt16($script:buf, $script:pos);  $script:pos += 2; return $v }
function RDdbl   { Need 8; $v = [BitConverter]::ToDouble($script:buf, $script:pos); $script:pos += 8; return $v }
function RDstr {
    Need 4
    $len = [BitConverter]::ToInt32($script:buf, $script:pos); $script:pos += 4
    if ($len -lt 0 -or $len -gt ($script:buf.Length - $script:pos)) { throw "bad string length $len at pos $($script:pos)" }
    $s = $enc1252.GetString($script:buf, $script:pos, $len)
    $script:pos += $len
    return $s
}
function RDcount([string]$what) {
    $n = RDdword
    if ($n -gt $MAXCOUNT) { throw "absurd count $n for $what at pos $($script:pos)" }
    return [int]$n
}

# --- the parser ---------------------------------------------------------------
# $w is a StringBuilder (or $null for scan-only). Returns a summary hashtable.
function Parse-WDA($w) {
    $script:pos = 0
    $emit = { param($t) if ($w) { [void]$w.AppendLine($t) } }
    $sum = @{}

    # ---- 5-byte header ----
    $h1 = RDword; $h2 = RDword; $h3 = RDbyte
    & $emit "================ WDA HEADER ================"
    & $emit ("header word1 = {0}   word2 = {1}   byte = {2}" -f $h1, $h2, $h3)
    & $emit ""

    # ---- SPELLS ----
    $nSpell = RDcount 'spells'
    $sum.spells = $nSpell
    & $emit ("================ SPELLS ({0}) ================" -f $nSpell)
    for ($i = 0; $i -lt $nSpell; $i++) {
        $id = RDdword
        $name = RDstr
        $mental = RDstr; $move = RDstr; $atkEx = RDstr; $dur = RDstr; $timer = RDstr
        $elem = RDdword
        $mana = RDstr
        $areaRange = RDdword; $vfx = RDdword; $rvfx = RDdword; $target = RDdword; $atkType = RDdword
        $mWis = RDdword; $mInt = RDdword; $mLvl = RDdword; $mStr = RDdword; $mEnd = RDdword
        $mAgi = RDdword; $mAtk = RDdword; $mArch = RDdword; $mDodge = RDdword; $mCS = RDdword
        $los = RDbyte; $skillExcl = RDbyte; $pvp = RDbyte; $flag = RDbyte
        $icon = RDdword
        $success = RDstr
        $desc = RDstr
        $nEff = RDcount 'spell effects'
        $effOut = New-Object System.Collections.ArrayList
        for ($e = 0; $e -lt $nEff; $e++) {
            $effId = RDdword
            $nParam = RDcount 'effect params'
            $params = New-Object System.Collections.ArrayList
            for ($p = 0; $p -lt $nParam; $p++) {
                $pmId = RDdword
                $pStr = RDstr
                [void]$params.Add("param $pmId = `"$pStr`"")
            }
            [void]$effOut.Add("effect id $effId : " + ($params -join '; '))
        }
        $nReq = RDcount 'spell reqs'
        $reqs = New-Object System.Collections.ArrayList
        for ($r = 0; $r -lt $nReq; $r++) { [void]$reqs.Add((RDdword)) }

        if (Pass-Filter $name) {
            & $emit "[spell]"
            & $emit "  ID = $id"
            & $emit "  name = `"$name`""
            & $emit "  element = $elem   mana cost = `"$mana`"   icon = $icon"
            & $emit "  area range = $areaRange   visual effect = $vfx   range visual effect = $rvfx"
            & $emit "  target type = $target   attack type = $atkType"
            & $emit "  min: wis=$mWis int=$mInt level=$mLvl str=$mStr end=$mEnd agi=$mAgi attack=$mAtk archery=$mArch dodge=$mDodge cs=$mCS"
            & $emit "  line of sight = $los   skill exclusive = $skillExcl   pvp check = $pvp   flag = $flag"
            & $emit "  mental exhaust = `"$mental`"   movement exhaust = `"$move`"   attack exhaust = `"$atkEx`""
            & $emit "  duration = `"$dur`"   timer frequency = `"$timer`"   success% = `"$success`""
            if ($desc) { & $emit "  description = `"$desc`"" }
            foreach ($x in $effOut) { & $emit "  $x" }
            if ($reqs.Count) { & $emit ("  requires spells: " + ($reqs -join ', ')) }
            & $emit ""
        }
    }

    # ---- MAPS ----
    $nMap = RDcount 'maps'
    $sum.maps = $nMap
    & $emit ("================ MAPS ({0}) ================" -f $nMap)
    for ($i = 0; $i -lt $nMap; $i++) {
        $mid = RDword
        $mname = RDstr
        $mw = RDword; $mh = RDword
        $skip = [int]([math]::Floor(($mw * $mh) / 2))
        Need $skip
        $script:pos += $skip
        & $emit ("[map] id={0}  name=`"{1}`"  width={2}  height={3}  (collision data {4} bytes skipped)" -f $mid, $mname, $mw, $mh, $skip)
    }
    & $emit ""

    # ---- ITEMS ----
    $nItem = RDcount 'items'
    $sum.items = $nItem
    & $emit ("================ ITEMS ({0}) ================" -f $nItem)
    for ($i = 0; $i -lt $nItem; $i++) {
        $itemName = RDstr
        $bindedID = RDdword
        $structID = RDdword
        $name = RDstr
        $appearance = RDdword
        $sellType = RDdword
        $equipPos = RDdword
        $buyFlag = RDdword
        $sellPrice = RDdword
        $strSellPrice = RDstr
        $size = RDdword
        $armorAC = RDdbl
        $paradePC = RDdbl
        $dodgeMalus = RDdword
        $armorMinEnd = RDdword
        $wpnDmg = RDstr
        $wpnAtk = RDdword
        $wpnStr = RDdword
        $wpnAgi = RDdword
        $lockKey = RDstr
        $lockDiff = RDdword
        $bookText = RDstr
        $contGold = RDdword
        $contGlobalResp = RDdword
        $contUserResp = RDdword
        $exhaust = RDstr
        $radiance = RDdword
        $charges = RDlong
        $minInt = RDdword
        $minWis = RDdword
        $intlID = RDdword
        $dropFlags = RDdword
        $unique = RDbyte
        $gmLoc = RDstr
        $canSummon = RDbyte
        $f1 = RDbyte
        $f2 = RDbyte
        # container groups
        $nCont = RDcount 'item containers'
        $contLines = New-Object System.Collections.ArrayList
        for ($c = 0; $c -lt $nCont; $c++) {
            $nci = RDcount 'container items'
            $items = New-Object System.Collections.ArrayList
            for ($k = 0; $k -lt $nci; $k++) { [void]$items.Add((RDstr)) }
            [void]$contLines.Add("group: " + ($items -join ', '))
        }
        # boosts
        $nBoost = RDcount 'item boosts'
        $boostLines = New-Object System.Collections.ArrayList
        for ($b = 0; $b -lt $nBoost; $b++) {
            $bBoost = RDdword; $bStat = RDdword; $bExh = RDstr; $bInt = RDdword; $bWis = RDdword
            [void]$boostLines.Add("boost=$bBoost stat=$bStat exhaust=`"$bExh`" minInt=$bInt minWis=$bWis")
        }
        # spells
        $nSp = RDcount 'item spells'
        $spLines = New-Object System.Collections.ArrayList
        for ($s = 0; $s -lt $nSp; $s++) {
            $sSpell = RDdword; $sInst = RDdword; $sLvl = RDdword
            [void]$spLines.Add("spell=$sSpell instilled=$sInst level=$sLvl")
        }

        if ((Pass-Filter $itemName) -or (Pass-Filter $name)) {
            & $emit "[item]"
            & $emit "  item ID (as text) = `"$itemName`""
            & $emit "  name = `"$name`""
            & $emit "  binded ID = $bindedID   struct ID = $structID   appearance = $appearance"
            & $emit "  sell type = $sellType   equip pos = $equipPos   buy flag = $buyFlag   sell price = $sellPrice (`"$strSellPrice`")"
            & $emit "  size = $size   armor AC = $(Fmt6 $armorAC)   parade % = $(Fmt6 $paradePC)   dodge malus = $dodgeMalus   min end = $armorMinEnd"
            & $emit "  weapon dmg = `"$wpnDmg`"   weapon attack = $wpnAtk   str = $wpnStr   agi = $wpnAgi"
            & $emit "  lock key = `"$lockKey`"   lock difficulty = $lockDiff"
            & $emit "  container gold = $contGold   global respawn = $contGlobalResp   user respawn = $contUserResp"
            & $emit "  radiance = $radiance   charges = $charges   min int = $minInt   min wis = $minWis   intl ID = $intlID"
            & $emit "  drop flags = $dropFlags   unique = $unique   can summon = $canSummon   flag1 = $f1   flag2 = $f2"
            if ($exhaust) { & $emit "  exhaust = `"$exhaust`"" }
            if ($gmLoc) { & $emit "  gm location = `"$gmLoc`"" }
            if ($bookText) { & $emit "  book text = `"$bookText`"" }
            foreach ($x in $contLines)  { & $emit "  container $x" }
            foreach ($x in $boostLines) { & $emit "  $x" }
            foreach ($x in $spLines)    { & $emit "  $x" }
            & $emit ""
        }
    }
    # item pods
    $nPod = RDcount 'item pods'
    $sum.itempods = $nPod
    & $emit ("---- ITEM PODS ({0}) ----" -f $nPod)
    for ($i = 0; $i -lt $nPod; $i++) {
        $pname = RDstr
        $px = RDlong; $py = RDlong; $pz = RDlong
        if (Pass-Filter $pname) { & $emit ("[item pod] `"{0}`"  pos = {1},{2},{3}" -f $pname, $px, $py, $pz) }
    }
    & $emit ""

    # ---- CREATURES ----
    $nCre = RDcount 'creatures'
    $sum.creatures = $nCre
    & $emit ("================ CREATURES ({0}) ================" -f $nCre)
    for ($i = 0; $i -lt $nCre; $i++) {
        $bindedID = RDdword
        $creID = RDstr
        $name = RDstr
        $end = RDdword; $agi = RDdword; $int = RDdword
        $val1 = RDlong; $val2 = RDlong; $val3 = RDlong; $val4 = RDlong
        $airR = RDdword; $earthR = RDdword; $waterR = RDdword; $fireR = RDdword; $darkR = RDdword; $lightR = RDdword
        $airP = RDdword; $earthP = RDdword; $waterP = RDdword; $fireP = RDdword; $darkP = RDdword; $lightP = RDdword
        $lvl = RDdword; $hp = RDdword; $dodge = RDdword
        $ac = RDdbl
        $appearance = RDdword
        $dBody = RDdword; $dFeet = RDdword; $dGloves = RDdword; $dHelm = RDdword; $dLegs = RDdword
        $dWeapon = RDdword; $dShield = RDdword; $dCape = RDdword
        $aggr = RDlong
        $clanID = RDdword
        $speed = RDdword
        $xpHit = RDdbl; $xpDeath = RDdbl
        $minGold = RDdword; $maxGold = RDdword
        $canAtk = RDbyte; $changeTgt = RDbyte
        $friendly = RDdword
        $nAtk = RDcount 'creature attacks'
        $atkLines = New-Object System.Collections.ArrayList
        for ($a = 0; $a -lt $nAtk; $a++) {
            $dmg = RDstr
            $aSkill = RDdword; $aPct = RDdword; $aSpell = RDdword; $aMin = RDdword; $aMax = RDdword
            [void]$atkLines.Add("damage=`"$dmg`" attack level=$aSkill percentage=$aPct spell ID=$aSpell cast range=$aMin to $aMax")
        }
        $nDead = RDcount 'creature dead flags'
        $deadLines = New-Object System.Collections.ArrayList
        for ($d = 0; $d -lt $nDead; $d++) {
            $df = RDdword; $dv = RDdword; $dinc = RDbyte
            [void]$deadLines.Add("flag=$df value=$dv increment=$dinc")
        }
        $nDrop = RDcount 'creature drops'
        $dropLines = New-Object System.Collections.ArrayList
        for ($dr = 0; $dr -lt $nDrop; $dr++) {
            $itemID = RDdword; $pct = RDdbl
            [void]$dropLines.Add(("item {0} ({1}% chances)" -f $itemID, (Fmt2 $pct)))
        }

        if ((Pass-Filter $creID) -or (Pass-Filter $name)) {
            & $emit "[creature]"
            & $emit "  binded ID = $bindedID"
            & $emit "  ID (as text) = `"$creID`""
            & $emit "  name = `"$name`""
            & $emit "  endurance = $end   agility = $agi   intelligence = $int"
            & $emit "  value1 = $val1   value2 = $val2   value3 = $val3   value4 = $val4   (engine-unnamed: strength/wisdom/etc.)"
            & $emit "  resist: air=$airR earth=$earthR water=$waterR fire=$fireR dark=$darkR light=$lightR"
            & $emit "  power:  air=$airP earth=$earthP water=$waterP fire=$fireP dark=$darkP light=$lightP"
            & $emit "  level = $lvl   health points = $hp   dodge = $dodge   armor class = $(Fmt6 $ac)"
            & $emit "  appearance(skin) = $appearance   speed = $speed"
            & $emit "  dress: body=$dBody feet=$dFeet gloves=$dGloves helm=$dHelm legs=$dLegs weapon=$dWeapon shield=$dShield cape=$dCape"
            & $emit "  aggressivity = $aggr   clan ID = $clanID   friendly ID = $friendly"
            & $emit "  XP per hit = $(Fmt6 $xpHit)   XP per death = $(Fmt6 $xpDeath)"
            & $emit "  gold: min=$minGold max=$maxGold   can attack=$canAtk   change target after attack=$changeTgt"
            $an = 1; foreach ($x in $atkLines)  { & $emit "  attack ${an}: $x"; $an++ }
            foreach ($x in $deadLines) { & $emit "  dead flag: $x" }
            $dn = 1; foreach ($x in $dropLines) { & $emit "  dropped item ${dn}: $x"; $dn++ }
            & $emit ""
        }
    }

    # ---- HIVES (creature groups / spawns) ----
    $nHive = RDcount 'hives'
    $sum.hives = $nHive
    & $emit ("================ CREATURE GROUPS / HIVES ({0}) ================" -f $nHive)
    for ($i = 0; $i -lt $nHive; $i++) {
        $minEmerge = RDdword
        $maxEmerge = RDdword
        $maxChildren = RDdword
        $range = RDdword
        $larva = RDstr
        $nGrp = RDcount 'hive larva groups'
        $grps = New-Object System.Collections.ArrayList
        for ($g = 0; $g -lt $nGrp; $g++) { [void]$grps.Add((RDstr)) }
        $nPod = RDcount 'hive pods'
        $pods = New-Object System.Collections.ArrayList
        for ($p = 0; $p -lt $nPod; $p++) {
            $px = RDlong; $py = RDlong; $pz = RDlong
            [void]$pods.Add("$px,$py,$pz")
        }
        $match = (Pass-Filter $larva)
        if (-not $match) { foreach ($g in $grps) { if (Pass-Filter $g) { $match = $true; break } } }
        if ($match) {
            & $emit "[creature group]"
            & $emit "  minimum spawn time = $minEmerge   (seconds)"
            & $emit "  maximum spawn time = $maxEmerge   (seconds)"
            & $emit "  number of spawns = $maxChildren"
            & $emit "  range = $range"
            & $emit "  name = `"$larva`""
            $gn = 1; foreach ($g in $grps) { & $emit "  creature ${gn}'s ID (as text) = `"$g`""; $gn++ }
            $pn = 1; foreach ($p in $pods) { & $emit "  spawn position ${pn} = $p"; $pn++ }
            & $emit ""
        }
    }

    # ---- AREA LINKS ----
    $nLink = RDcount 'area links'
    $sum.links = $nLink
    & $emit ("================ AREA LINKS ({0}) ================" -f $nLink)
    for ($i = 0; $i -lt $nLink; $i++) {
        $sx = RDlong; $sy = RDlong; $sz = RDlong; $dx = RDlong; $dy = RDlong; $dz = RDlong
        if ($Filter -eq '') { & $emit ("[link] {0},{1},{2}  ->  {3},{4},{5}" -f $sx, $sy, $sz, $dx, $dy, $dz) }
    }
    & $emit ""

    # ---- CLANS ----
    $highClan = RDdword
    $nClan = RDcount 'clans'
    $sum.clans = $nClan
    & $emit ("================ CLANS (highest id {0}, {1} relations) ================" -f $highClan, $nClan)
    for ($i = 0; $i -lt $nClan; $i++) {
        $c1 = RDword; $c2 = RDword; $niv = RDshort
        if ($Filter -eq '') { & $emit ("[clan relation] clan1={0} clan2={1} level={2}" -f $c1, $c2, $niv) }
    }
    $nClanName = RDcount 'clan names'
    & $emit ("---- CLAN NAMES ({0}) ----" -f $nClanName)
    for ($i = 0; $i -lt $nClanName; $i++) {
        $idx = RDshort; $cname = RDstr
        if (Pass-Filter $cname) { & $emit ("[clan] index={0} name=`"{1}`"" -f $idx, $cname) }
    }
    & $emit ""

    # ---- QUEST FLAGS ----
    $nQuest = RDcount 'quest flags'
    $sum.quests = $nQuest
    & $emit ("================ QUEST FLAGS ({0}) ================" -f $nQuest)
    for ($i = 0; $i -lt $nQuest; $i++) {
        $qv = RDdword; $qname = RDstr
        if (Pass-Filter $qname) { & $emit ("[quest flag] value={0} name=`"{1}`"" -f $qv, $qname) }
    }
    & $emit ""

    # ---- MISC ----
    $isMisc = RDbyte
    $sum.misc = $isMisc
    if ($isMisc -eq 1) {
        & $emit "================ MISC DATA ================"
        $nAI = RDcount 'appearance items'
        & $emit ("---- APPEARANCE ITEMS ({0}) ----" -f $nAI)
        for ($i = 0; $i -lt $nAI; $i++) { $id = RDdword; $n = RDstr; if (Pass-Filter $n) { & $emit ("[appearance item] id={0} name=`"{1}`"" -f $id, $n) } }

        $nAM = RDcount 'appearance monsters'
        & $emit ("---- APPEARANCE MONSTERS ({0}) ----" -f $nAM)
        for ($i = 0; $i -lt $nAM; $i++) { $id = RDdword; $idc = RDdword; $n = RDstr; if (Pass-Filter $n) { & $emit ("[appearance monster] id={0} idc={1} name=`"{2}`"" -f $id, $idc, $n) } }

        $nIL = RDcount 'item locations'
        & $emit ("---- ITEM LOCATIONS ({0}) ----" -f $nIL)
        for ($i = 0; $i -lt $nIL; $i++) { $n = RDstr; if (Pass-Filter $n) { & $emit ("[item location] `"{0}`"" -f $n) } }

        $nSI = RDcount 'spell icons'
        & $emit ("---- SPELL ICONS ({0}) ----" -f $nSI)
        for ($i = 0; $i -lt $nSI; $i++) { $id = RDdword; $n = RDstr; if (Pass-Filter $n) { & $emit ("[spell icon] id={0} name=`"{1}`"" -f $id, $n) } }

        $nVE = RDcount 'visual effects'
        & $emit ("---- VISUAL EFFECTS ({0}) ----" -f $nVE)
        for ($i = 0; $i -lt $nVE; $i++) { $id = RDdword; $n = RDstr; if (Pass-Filter $n) { & $emit ("[visual effect] id={0} name=`"{1}`"" -f $id, $n) } }
        & $emit ""
    }

    $sum.consumed = $script:pos
    $sum.total = $script:buf.Length
    $sum.remainder = $script:buf.Length - $script:pos
    return $sum
}

function Pass-Filter([string]$name) {
    if ($Filter -eq '') { return $true }
    if ($null -eq $name) { return $false }
    return $name.ToLower().Contains($Filter.ToLower())
}

# --- main ---------------------------------------------------------------------
if (-not (Test-Path -LiteralPath $Path)) { Write-Error "File not found: $Path"; exit 1 }
$raw = [System.IO.File]::ReadAllBytes((Resolve-Path -LiteralPath $Path).Path)
Write-Host ("Loaded {0} ({1:N0} bytes)" -f (Split-Path $Path -Leaf), $raw.Length)
if ($raw.Length -lt 50) {
    Write-Warning ("This file is only {0} bytes - too small to be a world-data WDA (which is >=~50 bytes even when empty). It is probably an empty stub or a different file type. Nothing to decompile." -f $raw.Length)
    exit 0
}

# choose buffer (crypt detection)
function Try-Scan([byte[]]$candidate) {
    $script:buf = $candidate
    try {
        $s = Parse-WDA $null
        $s.ok = ($s.remainder -ge 0 -and $s.remainder -lt 64)
        $s.error = $null
        $s.atPos = $script:pos
        return $s
    } catch {
        return @{ ok = $false; error = $_.Exception.Message; atPos = $script:pos; remainder = $candidate.Length - $script:pos }
    }
}

$chosen = $null
$chosenLabel = ''
switch ($Crypt) {
    'off' { $chosen = $raw; $chosenLabel = 'plaintext (forced)' }
    'on'  { $chosen = (Decrypt-Bytes $raw); $chosenLabel = 'XOR-decrypted (forced)' }
    'auto' {
        Write-Host "Auto-detecting encryption..."
        $dec = Decrypt-Bytes $raw
        $sDec = Try-Scan $dec
        $sRaw = Try-Scan $raw
        if ($sDec.ok) { $chosen = $dec; $chosenLabel = 'XOR-decrypted' }
        elseif ($sRaw.ok) { $chosen = $raw; $chosenLabel = 'plaintext' }
        else {
            # neither fully parsed: pick whichever advanced furthest, and report why
            Write-Warning "Auto-detect: neither mode parsed to completion."
            Write-Host ("  XOR-decrypted: reached pos {0:N0}/{1:N0}; error: {2}" -f $sDec.atPos, $raw.Length, $sDec.error)
            Write-Host ("  plaintext:     reached pos {0:N0}/{1:N0}; error: {2}" -f $sRaw.atPos, $raw.Length, $sRaw.error)
            if ($sDec.atPos -ge $sRaw.atPos) { $chosen = $dec; $chosenLabel = 'XOR-decrypted (best-effort)' }
            else { $chosen = $raw; $chosenLabel = 'plaintext (best-effort)' }
        }
    }
}
Write-Host "Mode: $chosenLabel"

# real parse with output
$sb = New-Object System.Text.StringBuilder
$script:buf = $chosen
$parseError = $null
try {
    $summary = Parse-WDA $sb
} catch {
    $parseError = $_.Exception.Message
    $summary = @{ spells = '?'; maps = '?'; items = '?'; itempods = '?'; creatures = '?'; hives = '?'; links = '?'; clans = '?'; quests = '?'; misc = '?'; consumed = $script:pos; total = $script:buf.Length; remainder = $script:buf.Length - $script:pos }
    [void]$sb.AppendLine("")
    [void]$sb.AppendLine("*** PARSING STOPPED at byte $($script:pos): $parseError ***")
}

if ($Out -eq '') { $Out = "$Path.decompiled.txt" }
[System.IO.File]::WriteAllText($Out, $sb.ToString(), $enc1252)

Write-Host ""
Write-Host "==================== SUMMARY ===================="
Write-Host ("spells={0}  maps={1}  items={2}  itempods={3}  creatures={4}  hives={5}" -f $summary.spells, $summary.maps, $summary.items, $summary.itempods, $summary.creatures, $summary.hives)
Write-Host ("links={0}  clans={1}  quests={2}  misc={3}" -f $summary.links, $summary.clans, $summary.quests, $summary.misc)
Write-Host ("consumed {0:N0} / {1:N0} bytes  (remainder {2})" -f $summary.consumed, $summary.total, $summary.remainder)
if ($parseError) {
    Write-Warning "Parsing stopped early at byte $($summary.consumed): $parseError"
    Write-Host "Partial output was still written. Tell me the section/byte and I'll adjust the format."
}
elseif ($summary.remainder -ge 64) {
    Write-Warning "Large trailing remainder ($($summary.remainder) bytes) - the parse may be misaligned. Try -Crypt on/off."
}
Write-Host ""
Write-Host "Output written to: $Out"
