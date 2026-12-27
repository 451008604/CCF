import assert from 'assert';
import { WsClient } from 'tsrpc';
import { webSocketServer } from '../../src';
import { hall } from '../../src/models/Hall';
import { RoomModel, RoomStatus } from '../../src/shared/global/data';
import { serviceProto, ServiceType } from '../../src/shared/protocols/serviceProto';
import { startRoomServer } from '../../src/roomServer';

describe('房间生命周期', function () {
    this.timeout(8000);
    const clients: WsClient<ServiceType>[] = [];
    let address: string;

    before(async () => {
        // 使用本地临时端口和真实协议，禁止测试触发第三方退房请求。
        address = await startRoomServer(0);
    });

    afterEach(async () => {
        await Promise.all(clients.splice(0).map(client => client.disconnect()));
        await waitFor(() => webSocketServer.connections.length === 0);
        hall.rooms.clear();
    });

    after(async () => {
        await webSocketServer.stop();
    });

    async function waitFor(condition: () => boolean) {
        for (let i = 0; i < 100; i++) {
            if (condition()) return;
            await new Promise(resolve => setTimeout(resolve, 10));
        }
        assert.fail('等待房间状态更新超时');
    }

    async function player(id: string) {
        const client = new WsClient(serviceProto, { server: address, json: true, logger: undefined });
        clients.push(client);
        const updates: RoomModel[] = [];
        client.listenMsg('RoomUpdate', msg => { updates.push(msg.roomInfo); });
        assert.ok((await client.connect()).isSucc);
        const join = (roomId = 'demo', peopleNum = 2) => client.callApi('JoinRoom', {
            roomId, peopleNum,
            userInfo: { userId: id, userName: id, token: 'test', headImg: '', score: 0, gold: 0, changeScore: 0, selectIdx: -1, pos: 0 }
        });
        return { client, updates, join };
    }

    it('创建房间、列出等待房间、重复加入不占新座，满员后拒绝其他人', async () => {
        const a = await player('a'), b = await player('b'), c = await player('c');
        assert.ok((await a.join()).isSucc);
        assert.ok((await a.join()).isSucc);
        const list = await b.client.callApi('RoomList', {});
        assert.ok(list.isSucc && list.res.roomList.length === 1);
        assert.strictEqual(list.res.roomList[0].users.a.token, '');
        const room = hall.rooms.get('demo')!;
        assert.deepStrictEqual(Object.keys(room.users), ['a']);
        assert.ok((await b.join()).isSucc);
        assert.strictEqual(room.roomStatus, RoomStatus.GAME_START);
        assert.ok((await b.join()).isSucc);
        assert.strictEqual((await c.join()).isSucc, false);
        assert.strictEqual(hall.rooms.get('demo'), room);
        assert.deepStrictEqual(Object.keys(room.users), ['a', 'b']);
        const full = await a.client.callApi('RoomList', {});
        assert.ok(full.isSucc && full.res.roomList.length === 0);
    });

    it('空房号自动建房，重试沿用房间，非法人数不建房', async () => {
        const a = await player('a'), b = await player('b');
        assert.strictEqual((await a.join('', 0)).isSucc, false);
        assert.strictEqual(hall.rooms.size, 0);
        assert.ok((await a.join('')).isSucc);
        assert.ok((await a.join('')).isSucc);
        assert.ok((await b.join('')).isSucc);
        assert.strictEqual(hall.rooms.size, 2);
    });

    it('错误选择不消耗回合，正常结算后拒绝新玩家', async () => {
        const a = await player('a'), b = await player('b'), c = await player('c');
        assert.ok((await a.join()).isSucc);
        assert.ok((await b.join()).isSucc);
        assert.strictEqual((await b.client.callApi('UserSelect', { idx: 1 })).isSucc, false);
        assert.strictEqual((await a.client.callApi('UserSelect', { idx: 2 })).isSucc, false);
        for (const participant of [a, b, b, a]) {
            assert.ok((await participant.client.callApi('UserSelect', { idx: 0 })).isSucc);
        }
        await waitFor(() => a.updates.some(update => update.roomStatus === RoomStatus.GAME_END));
        assert.ok((await a.client.callApi('ExitRoom', {})).isSucc);
        assert.strictEqual((await c.join()).isSucc, false);
        assert.strictEqual(hall.rooms.get('demo')!.roomStatus, RoomStatus.GAME_DISMISS);
    });

    for (const disconnect of [false, true]) {
        it((disconnect ? '断线' : '主动退出') + '后回到等待，补位重新开局，最后一人离开删除房间', async () => {
            const a = await player('a'), b = await player('b'), c = await player('c');
            assert.ok((await a.join()).isSucc);
            assert.ok((await b.join()).isSucc);
            assert.ok((await a.client.callApi('UserSelect', { idx: 1 })).isSucc);
            const room = hall.rooms.get('demo')!;
            await waitFor(() => a.updates.some(update => update.currentUserId === 'b'));
            a.updates.length = 0;
            assert.strictEqual(room.currentUserId, 'b');
            if (disconnect) await b.client.disconnect();
            else assert.ok((await b.client.callApi('ExitRoom', {})).isSucc);
            await waitFor(() => !room.users.b);
            assert.strictEqual(room.roomStatus, RoomStatus.GAME_WAIT);
            assert.strictEqual(room.users.a.selectIdx, -1);
            assert.strictEqual(room.users.a.changeScore, 0);
            assert.strictEqual(room.round, 0);
            await waitFor(() => a.updates.some(update => update.roomStatus === RoomStatus.GAME_WAIT && update.users.a.selectIdx === -1 && !update.users.b && update.currentUserId === ''));
            assert.ok((await c.join()).isSucc);
            assert.strictEqual(room.currentUserId, 'a');
            assert.ok((await a.client.callApi('UserSelect', { idx: 0 })).isSucc);
            assert.ok((await a.client.callApi('ExitRoom', {})).isSucc);
            assert.ok((await c.client.callApi('ExitRoom', {})).isSucc);
            assert.strictEqual(hall.rooms.size, 0);
        });
    }

    it('同一连接不能留在两个房间，不同连接不能占用同一玩家', async () => {
        const a = await player('a'), duplicate = await player('a');
        assert.ok((await a.join()).isSucc);
        assert.strictEqual((await a.join('another')).isSucc, false);
        assert.strictEqual((await duplicate.join()).isSucc, false);
        assert.strictEqual(hall.rooms.size, 1);
    });
});
