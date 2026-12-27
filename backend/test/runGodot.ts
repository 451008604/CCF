import { spawn } from 'child_process';
import { webSocketServer } from '../src';
import { startRoomServer } from '../src/roomServer';

async function run() {
    const address = await startRoomServer(0);
    try {
        // 使用动态端口，避免测试误连正在运行的开发服。
        const child = spawn(process.argv[2], [
            '--headless', '--main-pack', process.argv[3], '--quit-after', '6000', 'res://checks/smoke.tscn'
        ], { stdio: 'inherit', env: { ...process.env, CCF_TEST_WS: address } });
        process.exitCode = await new Promise<number>((resolve, reject) => {
            child.on('error', reject);
            child.on('exit', code => resolve(code ?? 1));
        });
    } finally {
        await webSocketServer.stop();
    }
}

run().catch(error => { console.error(error); process.exitCode = 1; });
