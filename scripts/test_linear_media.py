"""Offline receipt checks. No real team or network access is used."""
from types import SimpleNamespace
import unittest
from unittest.mock import AsyncMock, patch

from linear_media import attachment_matches


class AttachmentChecks(unittest.IsolatedAsyncioTestCase):
    def setUp(self):
        self.sync = SimpleNamespace(
            session=object(),
            ledger={"test": {"attachments": {"LAB-1/First": {"id": "archived"}}}},
        )
        self.rows = [{"id": str(i), "title": f"Clip {i}"} for i in range(50)]
        self.archive = {"id": "archived", "title": "First"}

    async def find(self, title="First"):
        return await attachment_matches(self.sync, "test", {"id": "LAB-1", "attachments": self.rows}, title)

    async def test_uses_recorded_id_for_metadata(self):
        with patch("linear_media.call", new_callable=AsyncMock, return_value=self.archive) as call:
            self.assertEqual(await self.find(), [self.archive])
            call.assert_awaited_once_with(self.sync.session, "get_attachment", id="archived", format="url")

    async def test_rejects_missing_or_mismatched_ids(self):
        for invalid in [{}, {"id": "other", "title": "First"}, {"id": "archived", "title": "Second"}]:
            with patch("linear_media.call", new_callable=AsyncMock, return_value=invalid):
                with self.assertRaises(ValueError):
                    await self.find()

    async def test_does_not_guess_an_attachment(self):
        with patch("linear_media.call", new_callable=AsyncMock) as call:
            self.assertEqual(await self.find("Unrecorded"), [])
            self.rows.pop()
            self.assertEqual(await self.find(), [])
            self.rows.append(self.archive)
            self.assertEqual(await self.find(), [self.archive])
            self.rows.append({"id": "other", "title": "First"})
            with self.assertRaises(ValueError):
                await self.find()
            call.assert_not_awaited()


if __name__ == "__main__":
    unittest.main()
