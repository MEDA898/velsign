"""Ephemeral identity, no repository secrets. Run from repository root."""
import datetime, hashlib, os, pathlib, plistlib, struct, subprocess, sys, tempfile, zipfile

with tempfile.TemporaryDirectory() as folder:
    base = pathlib.Path(folder)
    def cmd(*args):
        subprocess.run(args, cwd=folder, check=True)
    if len(sys.argv) > 1:
        binary = pathlib.Path(sys.argv[1]).read_bytes()
        framework = pathlib.Path(sys.argv[2]).read_bytes()
    else:
        (base/'tiny.c').write_text('int main(void) {return 0;}')
        cmd('xcrun','--sdk','iphoneos','clang','-arch','arm64','-miphoneos-version-min=16.0','tiny.c','-o','Tiny')
        binary = (base/'Tiny').read_bytes()
        (base/'kit.c').write_text('int kit(void) {return 1;}')
        cmd('xcrun','--sdk','iphoneos','clang','-arch','arm64','-miphoneos-version-min=16.0',
            '-dynamiclib','-install_name','@rpath/Kit.framework/Kit','kit.c','-o','Kit')
        framework = (base/'Kit').read_bytes()
    cmd('openssl','req','-x509','-newkey','rsa:2048','-nodes','-days','2','-subj','/CN=Local Test/OU=TEST000001','-keyout','key','-out','cert')
    cmd('openssl','x509','-in','cert','-outform','der','-out','cert.der')
    cmd('openssl','pkcs12','-export','-in','cert','-inkey','key','-passout','pass:local','-out','test.p12')
    now=datetime.datetime.now(datetime.timezone.utc).replace(tzinfo=None)
    team='TEST000001'
    profile=dict(Name='Local',TeamIdentifier=[team],ApplicationIdentifierPrefix=[team],
        DeveloperCertificates=[(base/'cert.der').read_bytes()], ProvisionedDevices=['TEST'],
        CreationDate=now,ExpirationDate=now+datetime.timedelta(days=1),
        Entitlements={'application-identifier':team+'.org.test.*','com.apple.developer.team-identifier':team,
                      'keychain-access-groups':[team+'.*'],'get-task-allow':True})
    (base/'profile').write_bytes(plistlib.dumps(profile))
    cmd('openssl','smime','-sign','-binary','-nodetach','-signer','cert','-inkey','key','-in','profile','-outform','DER','-out','test.mobileprovision')
    prefix='Payload/Tiny.app/'
    with zipfile.ZipFile(base/'test.ipa','w') as z:
        z.writestr(prefix+'Tiny',binary)
        kit=prefix+'Frameworks/Kit.framework/'
        z.writestr(kit+'Kit',framework)
        z.writestr(kit+'Info.plist',plistlib.dumps(dict(CFBundleName='Kit',CFBundleExecutable='Kit',
            CFBundleIdentifier='org.test.Kit',CFBundleVersion='1',CFBundlePackageType='FMWK')))
        z.writestr(prefix+'message.txt',b'velsign')
        z.writestr(prefix+'Info.plist',plistlib.dumps(dict(CFBundleName='Tiny',CFBundleExecutable='Tiny',
            CFBundleIdentifier='org.test.Tiny',CFBundleVersion='1',CFBundlePackageType='APPL'),fmt=plistlib.FMT_BINARY))
    subprocess.run(['cargo','run','--locked','--example','probe','--',folder],check=True)
    with zipfile.ZipFile(base/'result.ipa') as z:
        assert not z.testzip()
        assert z.read(kit+'Kit') != framework
        assert z.read(kit+'_CodeSignature/CodeResources')
        assert z.getinfo(prefix+'Tiny').external_attr >> 16 & 0o111
        assert z.read(prefix+'embedded.mobileprovision')==(base/'test.mobileprovision').read_bytes()
        info=z.read(prefix+'Info.plist')
        assert plistlib.loads(info)['CFBundleIdentifier']=='org.test.New'
        seal=z.read(prefix+'_CodeSignature/CodeResources')
        assert plistlib.loads(seal)['files2']['message.txt']['hash2']==hashlib.sha256(b'velsign').digest()
        data=z.read(prefix+'Tiny')
        pos=32
        for _ in range(struct.unpack_from('<I',data,16)[0]):
            kind,size=struct.unpack_from('<II',data,pos)
            if kind==29:
                offset=struct.unpack_from('<I',data,pos+8)[0]
                break
            pos+=size
        magic,length,count=struct.unpack_from('>III',data,offset)
        assert magic==0xfade0cc0
        blobs={}
        for i in range(count):
            slot,start=struct.unpack_from('>II',data,offset+12+i*8)
            start+=offset
            blobs[slot]=data[start:start+struct.unpack_from('>I',data,start+4)[0]]
        assert 7 in blobs and plistlib.loads(blobs[5][8:])['application-identifier']==team+'.org.test.New'
        cd=blobs[0]
        offset_hash=struct.unpack_from('>I',cd,16)[0]
        digest={1:hashlib.sha1,2:hashlib.sha256}[cd[37]]
        for k,b in [(1,info),(3,seal),(5,blobs[5]),(7,blobs[7])]:
            start=offset_hash-k*cd[36]
            assert cd[start:start+cd[36]]==digest(b).digest()
        (base/'cd').write_bytes(cd)
        (base/'cms').write_bytes(blobs[65536][8:])
        cmd('openssl','cms','-verify','-binary','-inform','DER','-in','cms','-content','cd','-noverify','-nointern','-certfile','cert','-out',os.devnull)
        print('IPA / CMS / CodeResources / entitlements OK')
