# ADR 0007 – Fysik och saker som går sönder

- **Status:** beslutad 2026-12-27 (Claude, på Jimmys uppdrag: allt ska kunna gå sönder, på olika sätt och i kombinationer. Första användning är en ny PANG! i WorldScript. På sikt ska WorldScript ersätta skjutbanans grafik.)
- **Problem:**
  - Motorn har ingen fysik. Allt som rör sig är tweens, och kollisioner är egen 2D-logik i `structure.gd`.
  - Föremål som skjuts, faller, träffas, stöts till eller kastas ska gå sönder olika beroende på orsak, material och träffpunkt. Bitarna ska studsa mot golv, väggar, möbler och varandra.
  - Skjutbanans egen lösning har flera begränsningar:
    - glaset är förkrossat i Blender
    - inga kroppar krockar med varandra
    - skräpet ligger kvar för evigt
- **Beslut:**
  1. **Godots inbyggda Jolt** (`physics/3d/physics_engine = "Jolt Physics"`). Den ingår i Godot 4.6, så det tillkommer inget nytt beroende. Den ger kroppar som krockar med varandra, sovläge och stabil stapling.
  2. **Fysiken är presentation.** Layouten (vad som finns och var) påverkas inte, och hashen är densamma. Det som går sönder under en körning är körtillstånd: id:n och deltillstånd, aldrig noder. Bitarnas exakta bana är inte deterministisk och får inte vara det som avgör logiken.
  3. **Brottbilden är deterministisk.** Fröet är `hash(entity_id, del, påverkan nr)`. Samma påverkan på samma föremål ger samma bitar.
  4. **`engine/damage/` (motor):**
     - `impact.gd`: orsak, punkt, riktning, energi och kontakt
     - `break_materials.json`: hur varje material går sönder, och vilka ytnamn som hör till vilket material
     - `fracture.gd`: procedurell uppdelning (skiva, skal, solid) kring träffpunkten
     - `breakables.gd`: plockning, deltillstånd, fästen, kroppar, kedjor, skräpbudget och händelser
     
     Motorn nämner aldrig content-id:n. En kind beskriver sina delar och fästen i manifestet (`"break"`). Utan ett sådant block går den sönder per yta eller som en helhet.
  5. **Kolliderare skapas lat**, bara kring det som händer:
     - väggar och golv från `structure`
     - möbler som lådor från layouten
     
     Bitar som har somnat fryses och kostar då nästan inget.
- **Följder:**
  - Allt som går sönder och rör sig ska förr eller senare gå genom `breakables` i stället för egna tweens. Spökeffekterna kan flyttas över efterhand.
  - Budgeten för antal aktiva kroppar följer kvalitetsprofilen. Logiken är densamma i alla profiler.
