#!/usr/bin/env python3
"""Play check through Studio's MCP, stage 3 commit J: «Мастер коллекции»
(tools/play/catalog_master_check.lua on the client; rows given by the
Studio-only Dev_GrantItem).
  1. Play on the Studio profile as it is: version 13, the track's keys and
     cosmetics as its rows reach (granted at the load's check);
  2. Dev_ResetProfile, then sea 1's main track to 16 of 21 (its flag and
     «Знаток»), then the track's rows:
       27 of 53 -- the card «Мастер коллекции: Тихая бухта · 50%», no coins,
       the ships' flags gold with the sea's mark (0.02 studs or more of
       margin on the thin axis);
       40 -- the title «Мастер Тихой бухты», orange, instead of «Знаток»;
       53 -- the figurehead rainbow (two colour samples differ), the
       banner, the chat's system line;
  3. the secret crew of sea 1: «Хранитель тайны Тихой бухты» turning round
     the hues, the card «Тайна: Тихая бухта», the record catalogSecrets["1"];
  4. the texts at the phone's width (the banner, the cards of seas 2, 4, 6,
     the book's lines, the 21 titles);
  5. Play again: nothing granted twice, no announcement.
Only DECISIONS' allowed tools. The profile ends at sea 1 with the track of
sea 1 full: run_autosend_check.py takes it back to sea 7.

usage: python3 tools/play/run_catalog_master_check.py
"""
import os
import sys
import time

sys.path.insert(0, os.path.dirname(__file__))
from mcp_session import GUI, Session, Checks, script  # noqa: E402


def main():
    with Session() as s:
        step = s.scenario(script("catalog_master_check.lua"), sea=1, since=0, count=0, variants="gold")
        checks = Checks()

        def give(kind, sea, count, variants):
            found, total, listed = step(kind, sea=sea, count=count, variants=variants).strip().split("|")
            ids = [x for x in listed.split(",") if x]
            if ids:
                calls = " ".join(
                    f'r.DevRemotes.Dev_GrantItem:FireServer("{x.split(".")[0]}", "{x.split(".")[1]}") task.wait(0.05)'
                    for x in ids)
                s.fire(calls)
                time.sleep(2.5)
            return int(found), int(total)

        def track_to(target):
            for variants in ("gold", "rainbow", "normal"):
                found, _ = give("rows", 1, 0, variants)
                if found >= target:
                    break
                give("rows", 1, target - found, variants)
            return give("rows", 1, 0, "gold")[0]

        def state():
            version, coins, keys, rewards, cosmetics, secrets = step("state").strip().split("|")
            return int(version), int(coins), keys, rewards, cosmetics, secrets

        # 1. The profile as it is.
        s.restart(stop_settle=5, start_settle=11)
        step("start")
        time.sleep(3)
        version, _, keys, _, cosmetics, _ = state()
        master_keys = [k for k in keys.split(",") if k.startswith("catalog_master_") or k.startswith("catalog_secret_")]
        checks.check("the Studio profile loads as version 13", version == 13, f"version {version}")
        checks.info("its track's keys granted at the load's check", ", ".join(master_keys) or "none")

        # 2. A new player, sea 1.
        s.fire('r.DevRemotes.Dev_ResetProfile:FireServer()')
        time.sleep(5)
        step("start")
        time.sleep(3)
        found, total = give("mainrows", 1, 0, "normal")
        if found < 16:
            give("mainrows", 1, 16 - found, "normal")
        time.sleep(2)
        world = step("world")
        checks.check("sea 1's main track at 16 of 21: its flag and «Знаток Тихой бухты»",
                     "flag normal/1" in world and "«Знаток Тихой бухты» tier normal" in world,
                     world.replace("\n", "; ")[:300])
        track_to(26)
        since = float(step("start").strip())
        time.sleep(2)
        _, coins0, keys, _, _, _ = state()
        checks.check("26 of 53: no master's key yet", "catalog_master_s1_50" not in keys, keys or "none")
        track_to(27)
        time.sleep(6)
        _, coins1, keys, rewards, cosmetics, _ = state()
        timeline = step("timeline", since=since)
        checks.check("27 of 53: 50%, the master's flag, no coins",
                     "catalog_master_s1_50" in keys and "master s1 50% 0 masterFlags" in rewards and coins1 == coins0,
                     f"rewards {rewards}; coins {coins1 - coins0:+d}")
        checks.check("the card «Мастер коллекции: Тихая бухта · 50%»",
                     "card=Мастер коллекции: Тихая бухта · 50%" in timeline, timeline.replace("\n", "; ")[:200])
        world = step("world")
        boats = [x for x in world.split("\n") if " flag " in x]
        gold_ok = bool(boats) and all("flag master/1" in x and "Metal" in x and "marks shown true/true" in x for x in boats)
        margins_ok = True
        for x in boats:
            part = x.split("margin ")[1].split(",")[0] if "margin " in x else "0/0"
            a, b = (float(v) for v in part.split("/"))
            margins_ok = margins_ok and a >= 0.0199 and b >= 0.0199
        checks.check("the ships' flags gold metal with the sea's mark, 0.02 studs of margin or more",
                     gold_ok and margins_ok, "; ".join(boats)[:400])
        track_to(39)
        time.sleep(4)
        _, _, keys, _, _, _ = state()
        checks.check("39 of 53: no 75% yet", "catalog_master_s1_75" not in keys, keys)
        track_to(40)
        time.sleep(6)
        world = step("world")
        checks.check("40 of 53: «Мастер Тихой бухты», orange, instead of «Знаток»",
                     "«Мастер Тихой бухты» tier master" in world and "1, 0.588235, 0.156863" in world,
                     world.split("\n")[-1])
        since = float(step("start").strip())
        time.sleep(2)
        track_to(53)
        time.sleep(7)
        _, _, keys, rewards, _, _ = state()
        world = step("world")
        boats = [x for x in world.split("\n") if " flag " in x]
        checks.check("53 of 53: 100%, the rainbow figurehead (its colour turns)",
                     "catalog_master_s1_100" in keys and bool(boats)
                     and all("figurehead master/1 shown true, changes true" in x for x in boats),
                     "; ".join(boats)[:400])
        chat = step("chat", since=since)
        checks.check("the announcement: a system line in the chat and the banner",
                     "получает радужную носовую фигуру: мастер коллекции Тихой бухты на 100%!" in chat
                     and "мастер коллекции: Тихая бухта!" in chat, chat[:400])

        # 3. The secret crew.
        since = float(step("start").strip())
        time.sleep(2)
        s.fire('r.DevRemotes.Dev_GrantItem:FireServer("crew_ghost_cabin_boy", "normal")')
        time.sleep(6)
        _, _, keys, rewards, _, secrets = state()
        world = step("world")
        timeline = step("timeline", since=since)
        checks.check("the secret crew: «Хранитель тайны Тихой бухты», its colour turning, the record",
                     "catalog_secret_s1" in keys and "«Хранитель тайны Тихой бухты» tier secret" in world
                     and "changes true" in world.split("\n")[-1] and secrets.startswith("1:crew_ghost_cabin_boy.normal@"),
                     f"{world.split(chr(10))[-1]}; {secrets}")
        checks.check("the card «Тайна: Тихая бухта»", "card=Тайна: Тихая бухта" in timeline,
                     timeline.replace("\n", "; ")[:200])

        # 4. The texts at the phone's width (the book open for its lines).
        s.click(f"{GUI}.Hud.Menu.Catalog")
        time.sleep(2)
        texts = step("texts")
        s.click(f"{GUI}.Hud.Menu.Catalog")
        failures = texts.strip().split("\n")[-1]
        checks.check("the texts at the phone's width: 14 px or more, fit (the banner in two lines)",
                     failures == "failures 0", failures)
        print(texts)

        # 5. Play again.
        _, _, keys_before, _, _, _ = state()
        s.restart(stop_settle=5, start_settle=11)
        step("start")
        time.sleep(4)
        _, _, keys_after, rewards, _, _ = state()
        chat = step("chat", since=0)
        checks.check("Play again: nothing granted twice, no announcement",
                     keys_after == keys_before and "LastChat «nil»" in chat, f"{rewards or 'no rewards'}; {chat[:200]}")
        checks.report()


if __name__ == "__main__":
    main()
