import { webSocketServer } from './index';
import { WsConnection } from 'tsrpc';
import joinRoom from './api/ApiJoinRoom';
import exitRoom from './api/ApiExitRoom';
import roomList from './api/ApiRoomList';
import userSelect from './api/ApiUserSelect';

// 演示与集成测试共用同一套真实房间接口，不加载登录、Redis 和外部退房通知。
export async function startRoomServer(port: number) {
    webSocketServer.options.port = port;
    webSocketServer.options.wss = undefined;
    // 访客示例没有登录环节，只接受本机连接。
    webSocketServer.flows.postConnectFlow.push(conn => {
        const ip = conn instanceof WsConnection ? conn.httpReq.socket.remoteAddress : undefined;
        if (ip !== '127.0.0.1' && ip !== '::1' && ip !== '::ffff:127.0.0.1') {
            conn.close('Local demo only');
        }
        return conn;
    });
    webSocketServer.implementApi('JoinRoom', joinRoom);
    webSocketServer.implementApi('ExitRoom', exitRoom);
    webSocketServer.implementApi('RoomList', roomList);
    webSocketServer.implementApi('UserSelect', userSelect);
    await webSocketServer.start();
    // 传入 0 时由系统分配端口，TSRPC 未提供查询实际监听端口的公开方法。
    const bound = port || Reflect.get(webSocketServer, '_httpServer').address().port;
    return 'ws://127.0.0.1:' + bound;
}

if (require.main === module) {
    startRoomServer(3010).then(address => console.log('房间示例已启动', address));
}
