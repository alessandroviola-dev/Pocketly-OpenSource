"""Verify app/widget metadata and, optionally, the signatures of a device build."""
import argparse
import pathlib
import plistlib
import subprocess

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('app', type=pathlib.Path)
parser.add_argument('--bundle-id', default='org.example.Pocketly')
parser.add_argument('--app-group', default=None)
parser.add_argument('--version', default='1.6.2')
parser.add_argument('--build', default='162')
parser.add_argument('--signed-team', help='Verify signed entitlements against this team')
args = parser.parse_args()
app = args.app
widget = app / 'PlugIns/NoraWidgetExtension.appex'
group = args.app_group or f'group.{args.bundle_id}'
root = pathlib.Path(__file__).resolve().parents[1] / 'NoraApp'


def require(condition, label):
    if not condition:
        raise SystemExit('FAIL: ' + label)


def plist(path):
    return plistlib.loads(path.read_bytes())


for bundle, target, suffix in [(app, 'NoraApp', ''), (widget, 'NoraWidgetExtension', '.NoraWidgetExtension')]:
    info = plist(bundle / 'Info.plist')
    identifier = args.bundle_id + suffix
    require(info['CFBundleIdentifier'] == identifier, 'bundle identifier')
    require(info['PocketlyAppGroup'] == group, 'App Group setting matches')
    require(info['CFBundleShortVersionString'] == args.version and info['CFBundleVersion'] == args.build, 'version')
    require(info['MinimumOSVersion'] == '26.0' and info['UIDeviceFamily'] == [1, 2], 'platforms')
    require(info['CFBundleDisplayName'].startswith('Pocketly'), 'branding')
    manifest = plist(bundle / 'PrivacyInfo.xcprivacy')
    require(manifest == plist(root / target / 'PrivacyInfo.xcprivacy'), 'manifest membership')
    require(not manifest['NSPrivacyTracking'] and not manifest['NSPrivacyTrackingDomains']
            and not manifest['NSPrivacyCollectedDataTypes'], 'privacy flags')
    if args.signed_team:
        subprocess.run(['codesign', '--verify', '--strict', bundle], check=True)
        ent = plistlib.loads(subprocess.check_output(['codesign', '-d', '--entitlements', ':-', bundle], stderr=subprocess.DEVNULL))
        require(ent['com.apple.developer.team-identifier'] == args.signed_team, 'signing team')
        require(ent['application-identifier'] == args.signed_team + '.' + identifier, 'application identifier')
        require(ent['com.apple.security.application-groups'] == [group], 'App Group entitlement')
    print(target + ': version, platform, privacy manifest and shared configuration OK')

info = plist(app / 'Info.plist')
for key in ['NSFaceIDUsageDescription', 'NSCalendarsFullAccessUsageDescription']:
    require('Pocketly' in info[key], 'purpose string ' + key)
require((app / 'Assets.car').is_file(), 'assets compiled')
print('App purpose strings and assets OK')
