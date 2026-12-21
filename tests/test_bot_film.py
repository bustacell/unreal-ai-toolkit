"""Tests for the bot film: the director's log lines are what the picker reads, and the docs name real options.

    python -m unittest discover -s tests -v
"""
import os
import re
import sys
import tempfile
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MAPGEN = os.path.join(ROOT, 'tools', 'mapgen')
sys.path.insert(0, MAPGEN)
try:
    import film_pick
except ImportError:
    film_pick = None


def read(*parts):
    with open(os.path.join(ROOT, *parts), encoding='utf-8-sig') as f:
        return f.read()


def director():
    d = ('unreal', 'DDFilm', 'Classes')
    return ''.join(read(*d, n) for n in sorted(os.listdir(os.path.join(ROOT, *d))) if n.endswith('.uc'))


class BotFilmTest(unittest.TestCase):
    @unittest.skipUnless(film_pick, 'needs numpy and opencv-python')
    def test_log(self):
        with tempfile.TemporaryDirectory() as d:
            p = os.path.join(d, 'a.cuts.txt')
            with open(p, 'w', encoding='utf-8') as f:
                f.write('ScriptLog: ForgeFilm rate 1.0\nScriptLog: ForgeFilm cut 0.0177 Dante pov\n'
                        'ScriptLog: ForgeFilm kill 2.0991 killer Dante > Skaarj Warrior\n'
                        'ScriptLog: ForgeFilm kill 3.5 off Krall > Ash\n'
                        'ScriptLog: ForgeFilm hunt 4.0 Ash > Krall 900\n')
            self.assertEqual(film_pick.read_log(p), ([0.0177], [(2.0991, 'killer')], 1.0))

    def test_director_writes_every_line_the_picker_reads(self):
        uc = director()
        for key in ('rate', 'cut', 'kill'):
            self.assertIn(f'"ForgeFilm {key} "', uc)

    def test_recorder_passes_options_the_director_reads(self):
        uc = director()
        options = set(re.findall(r'\?(Film\w+)=', read('tools', 'mapgen', 'Film-Map.ps1')))
        self.assertEqual(options, {'FilmTime', 'FilmBots', 'FilmSkill', 'FilmPov', 'FilmSpeed', 'FilmSettle'})
        for opt in options:
            self.assertIn(f'"{opt}"', uc)

    def test_quest_game_classes_exist(self):
        uc = read('unreal', 'DDFilm', 'Classes', 'DDQuestGame.uc')
        arsenal = re.findall(r'Arsenal\(\d\)="([\w.]+)"', uc)
        self.assertEqual(len(arsenal), int(re.search(r'Arsenal\[(\d+)\]', uc).group(1)))
        for path in arsenal:
            self.assertRegex(path, r'^Unreal(Share|I)\.\w+$')
        self.assertIn('DDFilm.DDQuestGame', read('tools', 'mapgen', 'Film-Map.ps1'))

    def test_documented_options_exist(self):
        params = set(re.findall(r'\$(\w+)', read('tools', 'mapgen', 'Film-Map.ps1').split('param(')[1].split('$ErrorAction')[0]))
        for doc in (('README.md',), ('.claude', 'skills', 'bot-film', 'SKILL.md')):
            for line in re.findall(r'Film-Map\.ps1 (-[^`#\n]*)', read(*doc)):
                for opt in re.findall(r'(?<!\S)-([A-Z]\w+)', line):
                    self.assertIn(opt, params)

    def test_codex_skill_matches(self):
        head = [read(d, 'skills', 'bot-film', 'SKILL.md').split('---')[1] for d in ('.claude', '.agents')]
        self.assertEqual(*head)


if __name__ == '__main__':
    unittest.main()
