# ADR 0010 – Zombiernas rörelser ur Quaternius Universal Animation Library (CC0)

- **Status:** beslutad 2026-12-31 (Claude, på Jimmys uppdrag 31/12: "rörelsemönstret måste vi få till … vi måste få
  till dessa MYCKET bättre … finns det inte rörelse github repon eller liknande?", sedan "kör på självständigt").
  Utvecklingskontraktet kräver en ADR för nya tillgångar.
- **Problem:** Zombiens rörelser var handskrivna sinuskurvor på 17 leder (gång, armar, ryck). De såg konstgjorda ut,
  och döden var en glidning till en fast pose (löst med ragdoll, utan nya tillgångar).
- **Beslut:**
  1. **Källa:** Quaternius *Universal Animation Library* 1 och 2 (Standard), CC0 1.0 (varje paket har License.txt;
     hämtade från OpenGameArt: `universal_animation_librarystandard.zip`, `universal_animation_library_2standard.zip`).
     Inspelade/handanimerade klipp på en vanlig människorigg. UAL2 har zombieklipp (gång, vila, klös), att resa sig
     från liggande, träffreaktioner; UAL1 löpning, hukande, träff i bröst och huvud.
  2. **Inga glb i förrådet.** `tools/bake_ual.py` (Python 3.10, numpy) läser glb-filerna och bakar de klipp spelet
     använder till `content/kinds/zombie/anim/clips.json`: per bildruta (30 per sekund) bålens läge, bålens, bröstets,
     nackens och huvudets vridning (skillnaden mot vilan) och riktningarna för överarm, underarm, hand, lår, smalben
     och fot, i karaktärens rum (y upp, framåt +z). Riktningar i stället för ledvinklar: klippen passar då vilken
     kropp som helst (MakeHuman-kropparna har olika mått), och riggens leder räknas fram vid körning.
     Bakningen är deterministisk; den körs bara när klippen ska ändras (verktyget, inte spelaren).
  3. **Rigg:** zombiens rigg spelar klippen (blandar dem mjukt, fasen delas mellan gång och lopp, farten följer hur
     fort spelet flyttar den så att fötterna inte glider). Krypandet och liggandet är kvar som förut (inget klipp),
     och ryck i huvudet och käken läggs ovanpå. `set_anim`, `hit_segments` och `die` är oförändrade.
     - Gång: UAL2 `Zombie_Walk_Fwd_Loop`; stå: `Zombie_Idle_Loop`; greppet: `Zombie_Scratch`; huka: UAL1
       `Crouch_Idle_Loop`; en träff: `Hit_Chest`/`Hit_Knockback` ovanpå en kort stund.
     - Rusningen: benen ur UAL1 `Jog_Fwd_Loop`, men armarna sträcks fram mot spelaren och bålen lutar fram (som
       filmzombier; joggarens armar såg ut som en motionär).
  4. **Storlek:** högst 1 MB för `clips.json`.
- **Följder:** fler klipp (eller Mixamo, som kräver konto och inte får spridas fristående) kan bakas på samma sätt
  utan att röra riggen. Ett annat skelett i källan behöver bara en ny namntabell i bakningen.
