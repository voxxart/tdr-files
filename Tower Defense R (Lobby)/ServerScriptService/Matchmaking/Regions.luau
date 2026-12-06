-- Roblox exposes player country, not a physical reserved-server location.
local Regions={}
local countries={
 NA='US CA MX GL BM PM AG AI AW BB BL BQ BS BZ CR CU CW DM DO GD GP GT HN HT JM KN KY LC MF MQ MS NI PA PR SV SX TC TT VC VG VI',
 SA='AR BO BR CL CO EC FK GF GY PE PY SR UY VE GS',
 EU='AD AL AT AX BA BE BG BY CH CZ DE DK EE ES FI FO FR GB GG GI GR HR HU IE IM IS IT JE LI LT LU LV MC MD ME MK MT NL NO PL PT RO RS RU SE SI SJ SK SM UA VA XK',
 AS='AF BD BN BT CN HK ID IN IO JP KG KH KP KR KZ LA LK MM MN MO MV MY NP PH PK SG TH TJ TL TM TW UZ VN',
 OC='AS AU CC CK CX FJ FM GU KI MH MP NC NF NR NU NZ PF PG PN PW SB TK TO TV UM VU WF WS',
 ME='AE AM AZ BH CY GE IL IQ IR JO KW LB OM PS QA SA SY TR YE',
 AF='AO BF BI BJ BW CD CF CG CI CM CV DJ DZ EG EH ER ET GA GH GM GN GQ GW KE KM LR LS LY MA MG ML MR MU MW MZ NA NE NG RE RW SC SD SH SL SN SO SS ST SZ TD TG TN TZ UG YT ZA ZM ZW',
}
for region,list in countries do for country in list:gmatch('%S+') do Regions[country]=region end end
function Regions.FromCountry(country)
 return if type(country)=='string' then Regions[string.upper(country)] or 'ANY' else 'ANY'
end
return Regions
