import tempfile,unittest
from pathlib import Path
import notes

class TestDeck(unittest.TestCase):
    def setUp(self):
        temp=tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.base=Path(temp.name).resolve()
        self.root=self.base/'notes'
        self.out=self.base/'vault'
        self.root.mkdir();self.out.mkdir()
        notes.errors.clear()
    def test_mixed(self):
        (self.root/'x.html').write_text('<title>T</title><h1>猫</h1><script>hidden</script><div>Hello &amp; hi</div><img src="pic.png"><img src="https://invalid.example/a.jpg">')
        (self.root/'pic.png').write_bytes(b'abc')
        (self.root/'nested').mkdir()
        m=self.root/'nested'/'a.md'
        m.write_bytes(b'---\r\ntags: [example]\r\n---\r\n[[Link]]')
        before={p:p.read_bytes() for p in self.root.rglob('*') if p.is_file()}
        rows=notes.scan(self.root)['notes']
        self.assertEqual(len(rows),2)
        self.assertEqual(rows[0]['title'],'猫')
        self.assertIn('Hello & hi',rows[0]['body'])
        self.assertNotIn('hidden',rows[0]['body'])
        result=notes.copy(self.root,self.out,rows)
        folder=Path(result['folder'])
        self.assertEqual(result['missing'],1)
        self.assertEqual(len(result['done']),2)
        self.assertEqual((folder/'nested/a.md').read_bytes(),m.read_bytes())
        self.assertEqual(next(folder.glob('*.png')).read_bytes(),b'abc')
        self.assertEqual(before,{p:p.read_bytes() for p in self.root.rglob('*') if p.is_file()})
        self.assertNotEqual(notes.copy(self.root,self.out,rows)['folder'],str(folder))
    def test_safety(self):
        f=self.root/'a.md';f.write_text('original')
        (self.root/'link.md').symlink_to(f)
        (self.root/'.obsidian').mkdir()
        (self.root/'.obsidian'/'hidden.md').write_text('hidden')
        rows=notes.scan(self.root)['notes']
        self.assertEqual(len(rows),1)
        with self.assertRaises(ValueError):notes.copy(self.root,self.root,rows)
        f.write_text('changed')
        self.assertEqual(notes.copy(self.root,self.out,rows)['done'],[])
    def test_escape(self):
        (self.base/'secret.png').write_bytes(b'private')
        (self.root/'s.png').symlink_to(self.base/'secret.png')
        (self.root/'a.htm').write_text('<img src="../secret.png"><img src="s.png"><p>![[x]]</p>')
        result=notes.copy(self.root,self.out,notes.scan(self.root)['notes'])
        self.assertEqual(result['missing'],2)
        self.assertFalse(list(Path(result['folder']).glob('*.png')))
    def test_images(self):
        import base64
        f=self.root/'a.html'
        data=base64.b64encode(b'example').decode()
        (self.root/'one two.jpg').write_bytes(b'photo')
        f.write_text(f'<p>Before</p><picture><source srcset="data:image/heic;base64,{data}"><img src="one%20two.jpg"></picture><p>After</p><picture><source srcset="data:image/png;base64,{data}"></picture><img src="https://example.invalid/no.png">')
        n=notes.scan(self.root)['notes'][0]
        self.assertEqual(n['images'],[{'index':0,'line':1},{'index':1,'line':3}])
        self.assertEqual(notes.preview(self.root,dict(n,index=0)),[base64.b64encode(b'photo').decode(),data])
        self.assertEqual(notes.preview(self.root,dict(n,index=1)),[data])
        self.assertNotIn(data,str(n))
        f.write_text('changed')
        self.assertEqual(notes.preview(self.root,dict(n,index=0)),[])
    def test_blocked_images(self):
        (self.root/'a.html').write_text('<img src="file:///etc/no.png"><img src="../outside.jpg"><img src="//example.invalid/file.png"><img src="data:image/svg+xml;base64,AA=="><img src="link.jpg">')
        (self.base/'outside.jpg').write_bytes(b'image')
        (self.root/'link.jpg').symlink_to(self.base/'outside.jpg')
        self.assertEqual(notes.scan(self.root)['notes'][0]['images'],[])
if __name__=='__main__':unittest.main()
