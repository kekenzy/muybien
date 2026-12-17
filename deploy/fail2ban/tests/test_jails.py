"""fail2ban の jail 設定のテスト（標準ライブラリだけで動く）

実行: python3 -m unittest discover -s deploy/fail2ban/tests -v
"""
import configparser
import unittest
from pathlib import Path

JAILS = Path(__file__).resolve().parents[1] / 'jail.d' / 'muybien.local'


class JailBackendTests(unittest.TestCase):
    def test_jails_reading_log_files_set_backend(self):
        # backend が systemd（journal）になると logpath が無視され、1件も遮断されない
        jails = configparser.ConfigParser(interpolation=None)
        self.assertTrue(jails.read(JAILS, encoding='utf-8'))
        names = [j for j in jails.sections() if 'logpath' in jails[j] or j == 'recidive']
        self.assertTrue({'sshd', 'nginx-limit-req', 'muybien-auth', 'muybien-scan'} <= set(names))
        for name in names:
            with self.subTest(jail=name):
                self.assertIn(jails[name].get('backend'), ('polling', 'auto'))


if __name__ == '__main__':
    unittest.main()
