// 在编辑器之外校验预制体引用，传入构建目录时同时检查网页资源。
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const ts = require('typescript');

const read = file => fs.readFileSync(path.join(__dirname, file), 'utf8');
const json = file => JSON.parse(read(file));
const source = ts.createSourceFile('NodePaths.ts', read('assets/Core/NodePaths.ts'), ts.ScriptTarget.Latest);
const paths = source.statements.find(ts.isVariableStatement).declarationList.declarations[0].initializer;
const bundles = ['MainBundle', 'ExampleBundle'];
let count = 0;
for (const bundle of bundles) {
    const dir = 'assets/Bundles/' + bundle;
    for (const file of fs.readdirSync(path.join(__dirname, dir)).filter(name => name.endsWith('.prefab'))) {
        const prefab = json(dir + '/' + file);
        const name = path.basename(file, '.prefab') + 'Prefab';
        const group = paths.properties.find(entry => entry.name.text === name);
        assert.ok(group, name);
        for (const field of group.initializer.properties) {
            let node = prefab[prefab[0].data.__id__];
            for (const segment of field.initializer.text.split('/')) {
                node = node._children.map(ref => prefab[ref.__id__]).find(child => child._name === segment);
                assert.ok(node, file + ' / ' + field.initializer.text);
            }
            count++;
        }
    }
}
assert.ok(count > 0);
const keys = lang => Object.keys(json('assets/Bundles/ExampleBundle/Res/i18n/' + lang + '.json')).sort();
assert.deepEqual(keys('en'), keys('zh'));
console.log('Cocos 节点路径和语言包检查通过，节点路径数', count);

if (process.argv[2]) {
    const root = path.resolve(process.argv[2]);
    const data = file => fs.readFileSync(path.join(root, file), 'utf8');
    const settings = JSON.parse(data('src/settings.json'));
    assert.equal(settings.launch.launchScene, 'db://assets/Main.scene');
    for (const file of ['index.html', 'index.js', 'cocos-js/cc.js']) assert.ok(data(file).length);
    for (const bundle of bundles) {
        const dir = 'assets/' + bundle;
        const config = JSON.parse(data(dir + '/config.json'));
        assert.equal(config.name, bundle);
        assert.ok(data(dir + '/index.js').length);
        for (const file of fs.readdirSync(path.join(__dirname, "assets/Bundles", bundle)).filter(name => name.endsWith('.prefab'))) {
            assert.ok(config.uuids.includes(json("assets/Bundles/" + bundle + '/' + file + '.meta').uuid), file);
        }
    }
    console.log('Cocos 网页入口、脚本和预制体清单检查通过');
}
