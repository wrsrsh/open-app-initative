from pathlib import Path
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import linear_atlas


class AtlasPublicationTests(unittest.TestCase):
    def setUp(self):
        self.refdir = linear_atlas.ROOT / 'apps/openapplebooks/references'

    def test_public_lookup(self):
        for href in ['../Sources/Reader.swift', 'issues.json', '../references/flows.json', '../verify.py']:
            link = linear_atlas.source_url(self.refdir, href)
            self.assertTrue(link.startswith(linear_atlas.REPOSITORY + '/blob/main/apps/openapplebooks/'))
            self.assertNotIn('/../', link)

    def test_never_links_local_copies_or_credentials(self):
        for href in ['../references/mobbin/screens/001.png', '../references/store/app.json',
                     '../../../.work/linear-state.json', '../../../scripts/progress.py',
                     '../artifacts/app.ipa', 'file:///private/source.swift', 'private.md?key=xyz']:
            self.assertIsNone(linear_atlas.source_url(self.refdir, href))

    def test_narrative_links_and_code_have_distinct_destinations(self):
        text = '[Passage](#s001) [Launch](#f1) [Reader](../Sources/Reader.swift) [PNG](../references/mobbin/screens/001.png)'
        body = linear_atlas.public_markdown(text, self.refdir)
        self.assertIn('mobbin.com/screens/', body)
        self.assertIn('mobbin.com/flows/', body)
        self.assertIn('github.com/wrsrsh/open-app-initative/blob/main/apps/openapplebooks/Sources/Reader.swift', body)
        self.assertNotIn('001.png', body)


if __name__ == '__main__':
    unittest.main()
