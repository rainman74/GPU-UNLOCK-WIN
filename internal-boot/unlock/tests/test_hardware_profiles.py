"""Check reviewed machine profiles stay wired and mutually exclusive."""
import pathlib
import re
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
REPO = ROOT.parents[1]
CLANG = sys.argv[1] if len(sys.argv) > 1 else 'clang'
BASE = [
    CLANG, '-std=c11', '-E', '-dM', '-x', 'c', '-',
    '-I', str(ROOT / 'compat'),
    '-I', str(REPO / 'deps/edk2/MdePkg/Include'),
    '-I', str(REPO / 'deps/edk2/MdePkg/Include/X64'),
]

PROFILES = {
    'b650m-3090fe': {
        'define': 'GU_PROFILE_B650M_3090FE',
        'name': 'ASUS-TUF-B650M-PLUS-WIFI-3057-RTX3090-FE',
        'board': '0x220410deU',
        'subsystem': '0x145410deU',
        'chip': '0xb72000a1U',
        'memory': '0x6000U',
        'prom': '8ea297373e9e5d3600ff41ad9fae88f2d14c98c017d100669f7333981da673b4',
        'aggregate': '0',
        'topo': '0',
        'hardware_tested': '0',
    },
    'b660m-3070ti': {
        'define': 'GU_PROFILE_B660M_3070TI',
        'name': 'ASUS-TUF-GAMING-B660M-E-D4-4003-RTX3070TI',
        'board': '0x248210deU',
        'subsystem': '0x50521462U',
        'chip': '0xb74000a1U',
        'memory': '0x2000U',
        'prom': 'f429aa1d5f0f18d11ed9a19503683a674fe3541ae77e959df8e732652c2b4df0',
        'aggregate': '1',
        'topo': '0',
        'hardware_tested': '0',
    },
    'b760m-3080lhr': {
        'define': 'GU_PROFILE_B760M_3080LHR',
        'name': 'MAXSUN-MS-TERMINATOR-B760M-D4-H7.8G-RTX3080LHR',
        'board': '0x221610deU',
        'subsystem': '0x20007377U',
        'chip': '0xb72000a1U',
        'memory': '0x2800U',
        'prom': '88a6bce1bd790d3e4c542cccafbbd88a7ef73e2e0bef34310d7e8ed780e56d25',
        'aggregate': '1',
        'topo': '1',
        'hardware_tested': '0',
    },
    'z590-ud-ac-3080lhr': {
        'define': 'GU_PROFILE_Z590_UD_AC_3080LHR',
        'name': 'GIGABYTE-Z590-UD-AC-F11B-RTX3080LHR-1458-403F',
        'board': '0x221610deU',
        'subsystem': '0x403f1458U',
        'chip': '0xb72000a1U',
        'memory': '0x2800U',
        'prom': '6e28441e80b3ab2560b4f7cacffb228194a0af44b2a8ed3f2450ed0302c13cc8',
        'aggregate': '0',
        'topo': '0',
        'hardware_tested': '1',
    },
}


def macro_map(defines):
    result = subprocess.run(
        BASE + ['-D' + define for define in defines],
        cwd=ROOT, input='#include "port.h"\n', text=True, capture_output=True,
    )
    if result.returncode != 0:
        raise AssertionError((defines, result.stderr))
    macros = {}
    for line in result.stdout.splitlines():
        match = re.match(r'#define\s+(\w+)\s+(.*)$', line)
        if match:
            macros[match.group(1)] = match.group(2).strip()
    return macros


def quoted(value):
    return '"' + value + '"'


def resolve(macros, value):
    """-dM lists replacement lists, not expansions; gpu-family.h defines
    GU_CHIP_ID through the family indirection, so follow the chain."""
    seen = set()
    while value in macros and value not in seen:
        seen.add(value)
        value = macros[value]
    return value


for profile, expected in PROFILES.items():
    macros = macro_map([expected['define']])
    assert macros['GU_PROFILE_NAME'] == quoted(expected['name']), (profile, macros.get('GU_PROFILE_NAME'))
    for key, macro in (
        ('board', 'GU_BOARD_ID'),
        ('subsystem', 'GU_BOARD_SUBSYSTEM'),
        ('chip', 'GU_CHIP_ID'),
        ('memory', 'GU_DEVICE_MEMORY_SIZE'),
    ):
        assert resolve(macros, macros[macro]) == expected[key], (profile, key, macros.get(macro))
    assert macros['GU_PROM_SHA256'] == quoted(expected['prom']), (profile, 'prom')
    assert macros['GU_CONSOLE_AGGREGATE'] == expected['aggregate'], (profile, 'aggregate')
    assert macros['GU_TOPO_B760M'] == expected['topo'], (profile, 'topo')
    assert macros['GU_PROFILE_HARDWARE_TESTED'] == expected['hardware_tested'], (profile, 'hardware_tested')
    status = 'hardware tested' if expected['hardware_tested'] == '1' else 'hardware untested'
    assert macros['GU_HARDWARE_TEST_STATUS'] == quoted(status), (profile, 'hardware status')

default = macro_map([])
assert default['GU_PROFILE_NAME'] == quoted(PROFILES['b650m-3090fe']['name']), default.get('GU_PROFILE_NAME')
assert default['GU_PROFILE_HARDWARE_TESTED'] == '0'

for first, second in (
    ('b650m-3090fe', 'b660m-3070ti'),
    ('b650m-3090fe', 'b760m-3080lhr'),
    ('b660m-3070ti', 'b760m-3080lhr'),
    ('z590-ud-ac-3080lhr', 'b650m-3090fe'),
    ('z590-ud-ac-3080lhr', 'b760m-3080lhr'),
):
    result = subprocess.run(
        BASE + ['-D' + PROFILES[first]['define'], '-D' + PROFILES[second]['define']],
        cwd=ROOT, input='#include "port.h"\n', text=True, capture_output=True,
    )
    assert result.returncode != 0 and 'Select exactly one machine profile' in result.stderr, (first, second, result.stderr)

for relative, required in (
    ('build.ps1', 'GU_PROFILE_B760M_3080LHR'),
    ('../Configure.ps1', 'b760m-3080lhr'),
    ('../install/headless-package.ps1', 'MAXSUN-MS-TERMINATOR-B760M-D4-H7.8G-RTX3080LHR'),
    ('../../research/headless/build-unlock.ps1', 'GU_PROFILE_B760M_3080LHR'),
    ('build.ps1', 'GU_PROFILE_Z590_UD_AC_3080LHR'),
    ('../Configure.ps1', 'z590-ud-ac-3080lhr'),
    ('../install/headless-package.ps1', 'GIGABYTE-Z590-UD-AC-F11B-RTX3080LHR-1458-403F'),
    ('../../research/headless/build-unlock.ps1', 'GU_PROFILE_Z590_UD_AC_3080LHR'),
):
    text = (ROOT / relative).read_text(encoding='utf-8-sig')
    assert required in text, relative

z590 = macro_map([PROFILES['z590-ud-ac-3080lhr']['define']])
assert z590['GU_FIRMWARE_PROFILE'] == 'GU_FIRMWARE_AMI_Z590_F11B'
for macro, expected in {
    'GU_BAR0_BASE': '0x40000000ULL',
    'GU_BAR0_END': '0x40ffffffULL',
    'GU_CONSOLE_TEXT_SIZE': '0x5e60U',
    'GU_CONSOLE_TEXT_STOP': '0x1000U',
    'GU_CONSOLE_TEXT_VERSION': '0x10U',
    'GU_CONSOLE_GFX_SIZE': '0x3ca0U',
    'GU_CONSOLE_GFX_STOP': '0xbd0U',
    'GU_CONSOLE_GFX_VERSION': '0x10U',
    'GU_EDID_IMAGE_SIZE': '0x9000U',
    'GU_EDID_STOP': '0x14c4U',
    'GU_EDID_TEXT_BYTES': '0x3ba2U',
    'GU_EDID_TEXT_SHA256': '"c225b1ee66f92be67d65b8e7d668a3b139e4540173fe098d016c551fb3badeeb"',
    'GU_NVGOP_VERSION': '0x6000aU',
    'GU_NVGOP_IMAGE_SIZE': '0x2be40U',
    'GU_NVGOP_STOP': '0x698U',
    'GU_NVGOP_TEXT_BYTES': '0x24426U',
    'GU_NVGOP_TEXT_SHA256': '"8924ba488419e5d82b524d10e8dd63bfe886f077026fae1a9cc03e25b920b276"',
    'GU_NO_EDID_DRIVER': '0',
}.items():
    assert z590.get(macro) == expected, (macro, z590.get(macro), expected)

print(f'PASS {len(PROFILES)} machine profiles, default, mutual exclusion and script wiring')
