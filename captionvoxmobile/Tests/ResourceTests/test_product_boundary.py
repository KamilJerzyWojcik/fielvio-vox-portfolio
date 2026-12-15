"""The FielvioVox source tree and iOS bundle manifest contain only Live."""
import json
from pathlib import Path
import plistlib
import unittest

APP = Path(__file__).resolve().parents[2]


class ProductBoundaryTests(unittest.TestCase):
    def test_ios_manifest_declares_screen_capture_and_no_call_permissions(self):
        manifest = plistlib.loads((APP / 'Resources/Info.plist').read_bytes())
        self.assertIn('NSScreenCaptureUsageDescription', manifest)
        self.assertIn('screen-capture', manifest['UIBackgroundModes'])
        for key in ('NSMicrophoneUsageDescription', 'CaptionVoxCallingURL', 'CFBundleURLTypes'):
            self.assertNotIn(key, manifest)

    def test_vox_sources_have_no_calling_feature_or_provider_configuration(self):
        self.assertTrue((APP / 'Sources/Platform/ScreenCaptureService.swift').is_file())
        self.assertFalse((APP / 'Sources/UI/Calling').exists())
        self.assertFalse((APP / 'Sources/App/CallModel.swift').exists())
        self.assertFalse((APP.parent / 'services/calling').exists())
        keys = json.loads((APP / 'Resources/Localizable.xcstrings').read_text())['strings']
        for key in ('mobile.tabCalls', 'mobile.privacyCallsBody', 'mobile.callsConnectTelnyx'):
            self.assertNotIn(key, keys)
