package backend;

import haxe.Timer;
import haxe.io.Bytes;
import sys.net.Address;
import sys.net.Host;
import sys.net.Socket;
import sys.net.UdpSocket;
import sys.thread.Thread;

typedef LanPacket = {seq:Int, data:Bytes, at:Float, tries:Int, passed:Int} // at: when it was last sent; passed: how many sent after it have arrived
typedef LanPeer = {stream:LanStream, to:Address, local:Socket, ended:Bool, over:Float} // local: this end of the game's own connection; over: when both ends had closed it, or -1

/**
	Lobbies through a UDP tunnel (playit.gg's free plan has no TCP ones). Lan only speaks TCP, so each end keeps a TCP connection to itself
	(127.0.0.1) and what goes through it travels as numbered UDP packets, sent again until they arrive (LanStream).
	Only the standard library is used here: tools/lantest runs it without the game.
**/
class LanUdp
{
	static inline var MAGIC:Int = 0x31554D4D; // "MMU1": how the packets look; the messages in them are LanProto's
	static inline var HEADER:Int = 17;
	static inline var MAX_PEERS:Int = 8;
	static inline var ANSWER_TIME:Float = 2.5; // seconds a host has to answer
	static inline var LINGER:Float = 2; // a closed connection still answers this long, for an end whose last ack was lost

	static var serving:Bool = false;

	/** The host: lets a tunnel program on this PC in at this port, to the lobby at the same TCP port while there is one. Stays for the next lobbies **/
	public static function serve(port:Int, open:Void->Bool)
	{
		if(serving) return;
		var udp = new UdpSocket();
		try udp.bind(new Host('127.0.0.1'), port) // not the whole network: nobody else needs it, and no firewall asks
		catch(e:Dynamic)
		{
			trace('No lobbies through a UDP tunnel: $e');
			udp.close();
			return;
		}
		serving = true;
		Thread.create(() -> {
			var peers:Map<String, LanPeer> = [];
			try while(true) pump(udp, peers, port, open) catch(e:Dynamic) trace('UDP lobbies stopped: $e');
			for (p in peers) if(p.local != null) p.local.close();
			udp.close();
			serving = false;
		});
	}

	/** The guest: a connection to the lobby at this address, or null if nothing there answers over UDP. Waits, so not on the game's thread **/
	public static function connect(host:String, port:Int):Socket
	{
		var udp = new UdpSocket();
		var game:Socket = null;
		try
		{
			var to = new Address();
			to.host = new Host(host).ip;
			to.port = port;
			var id:Int = (Std.random(0x10000) << 16) | Std.random(0x10000);
			if(!answered(udp, to, id)) throw 'no answer';

			var server = new Socket();
			server.bind(new Host('127.0.0.1'), 0);
			server.listen(1);
			game = new Socket();
			game.connect(new Host('127.0.0.1'), server.host().port);
			var local:Socket = server.accept();
			server.close();
			if(local.peer().port != game.host().port) // another program was quicker
			{
				local.close();
				throw 'not ours';
			}
			var peer:LanPeer = newPeer(udp, to, id, local);
			var peers:Map<String, LanPeer> = [key(to, id) => peer];
			Thread.create(() -> {
				try while(peers.iterator().hasNext()) pump(udp, peers) catch(e:Dynamic) {}
				if(peer.local != null) peer.local.close();
				udp.close();
			});
			return game;
		}
		catch(e:Dynamic)
		{
			if(game != null) game.close();
			udp.close();
			return null;
		}
	}

	static function answered(udp:UdpSocket, to:Address, id:Int):Bool
	{
		var buf = Bytes.alloc(2048), from = new Address();
		var end:Float = Timer.stamp() + ANSWER_TIME, next:Float = 0;
		while(Timer.stamp() < end)
		{
			if(Timer.stamp() >= next)
			{
				next = Timer.stamp() + 0.25;
				put(udp, to, id, LanStream.HELLO, 0, 0, null);
			}
			if(Socket.select([udp], null, null, 0.05).read.length < 1) continue;
			var n:Int = try udp.readFrom(buf, 0, buf.length, from) catch(e:Dynamic) 0; // Windows: an error if nobody is at that port
			if(n >= HEADER && buf.getInt32(0) == MAGIC && buf.getInt32(4) == id && buf.get(8) == LanStream.WELCOME && key(from, id) == key(to, id)) return true;
		}
		return false;
	}

	static function key(a:Address, id:Int):String return '${a.host}:${a.port}:$id';

	static function newPeer(udp:UdpSocket, to:Address, id:Int, local:Socket):LanPeer
	{
		local.setFastSend(true);
		return {stream: new LanStream(Timer.stamp(), put.bind(udp, to, id)), to: to, local: local, ended: false, over: -1};
	}

	static function put(udp:UdpSocket, to:Address, id:Int, type:Int, seq:Int, ack:Int, data:Bytes)
	{
		var b = Bytes.alloc(HEADER + (data == null ? 0 : data.length));
		b.setInt32(0, MAGIC);
		b.setInt32(4, id);
		b.set(8, type);
		b.setInt32(9, seq);
		b.setInt32(13, ack);
		if(data != null) b.blit(HEADER, data, 0, data.length);
		try udp.sendTo(b, 0, b.length, to) catch(e:Dynamic) {} // as if it was lost on the way
	}

	// one round: what came in, what the game sent, what has to be sent again. With `open`, new peers are let in
	static function pump(udp:UdpSocket, peers:Map<String, LanPeer>, port:Int = 0, ?open:Void->Bool)
	{
		var wait:Array<Socket> = [udp];
		for (p in peers) if(p.local != null && !p.ended && !p.stream.full()) wait.push(p.local);
		var ready:Array<Socket> = Socket.select(wait, null, null, peers.iterator().hasNext() ? 0.01 : 0.5).read;

		if(ready.contains(udp)) for (_ in 0...64)
		{
			packet(udp, peers, port, open);
			if(Socket.select([udp], null, null, 0).read.length < 1) break;
		}

		var now:Float = Timer.stamp();
		for (k => p in peers)
		{
			if(p.local != null && !p.ended && ready.contains(p.local))
			{
				var buf = Bytes.alloc(LanStream.CHUNK);
				var n:Int = try p.local.input.readBytes(buf, 0, buf.length) catch(e:Dynamic) 0;
				if(n > 0) p.stream.push(buf.sub(0, n), now) else end(p, now);
			}
			p.stream.tick(now);
			if(p.ended && p.local == null && p.stream.empty() && p.over < 0) p.over = now;
			if(p.stream.dead || (p.over >= 0 && now - p.over > LINGER))
			{
				if(p.local != null) p.local.close();
				p.local = null;
				peers.remove(k);
			}
		}
	}

	// the game closed its connection: the other end is told, after all that was sent before
	static function end(p:LanPeer, now:Float)
	{
		if(p.ended) return;
		p.ended = true;
		p.stream.push(Bytes.alloc(0), now);
	}

	static function packet(udp:UdpSocket, peers:Map<String, LanPeer>, port:Int, open:Void->Bool)
	{
		var buf = Bytes.alloc(2048), from = new Address();
		var n:Int = try udp.readFrom(buf, 0, buf.length, from) catch(e:Dynamic) 0;
		if(n < HEADER || n > HEADER + LanStream.CHUNK || buf.getInt32(0) != MAGIC) return;
		var id:Int = buf.getInt32(4), type:Int = buf.get(8), k:String = key(from, id), p:LanPeer = peers.get(k);
		if(type == LanStream.HELLO)
		{
			if(open == null) return;
			if(p == null)
			{
				if(!open() || Lambda.count(peers) >= MAX_PEERS) return;
				var local = new Socket();
				try local.connect(new Host('127.0.0.1'), port) catch(e:Dynamic) { local.close(); return; }
				peers.set(k, newPeer(udp, from, id, local));
			}
			return put(udp, from, id, LanStream.WELCOME, 0, 0, null);
		}
		if(p == null)
		{
			if(type == LanStream.DATA) put(udp, from, id, LanStream.GONE, 0, 0, null);
			return;
		}
		var now:Float = Timer.stamp();
		for (data in p.stream.got(type, buf.getInt32(9), buf.getInt32(13), buf.sub(HEADER, n - HEADER), now))
		{
			if(p.local == null) continue;
			var ok:Bool = data.length > 0;
			if(ok) try p.local.output.writeFullBytes(data, 0, data.length) catch(e:Dynamic) ok = false;
			if(!ok) // the other end closed it, or this game did
			{
				end(p, now);
				p.local.close();
				p.local = null;
			}
		}
	}
}

/** One end of a connection over packets that can be lost, doubled or out of order: what is pushed at one end comes out of the other's got() whole and in order **/
class LanStream
{
	public static inline var HELLO:Int = 0;
	public static inline var WELCOME:Int = 1;
	public static inline var DATA:Int = 2; // seq: its number; ack, here and in ACK: the first number not here yet
	public static inline var ACK:Int = 3; // seq: the packet that just came, or -1 to only show that this end is still here
	public static inline var GONE:Int = 4;

	public static inline var CHUNK:Int = 1100; // bytes: small enough for every network to carry in one piece
	// shortcut: at most this many on their way at once, however good or bad the network is (about 700 KB/s at 100 ms); measure the network if files ever go this way
	public static inline var WINDOW:Int = 64;
	static inline var DEAD:Float = 15; // seconds of silence
	static inline var ALIVE:Float = 2; // something is sent at least this often

	public var dead(default, null):Bool = false;

	var out:(type:Int, seq:Int, ack:Int, data:Bytes)->Void;
	var flight:Array<LanPacket> = []; // sent and not known to have arrived, oldest first
	var nextSeq:Int = 0;
	var expected:Int = 0;
	var early:Map<Int, Bytes> = []; // came before one that is missing
	var trip:Float = -1; // seconds there and back, and how much that changes
	var wobble:Float = 0;
	var heard:Float;
	var sent:Float;

	public function new(now:Float, out:(type:Int, seq:Int, ack:Int, data:Bytes)->Void)
	{
		heard = sent = now;
		this.out = out;
	}

	public function empty():Bool return flight.length < 1;

	/** Whether to wait before the next push **/
	public function full():Bool return flight.length > 0 && nextSeq - flight[0].seq >= WINDOW;

	public function push(data:Bytes, now:Float)
	{
		var p:LanPacket = {seq: nextSeq++, data: data, at: now, tries: 0, passed: 0};
		flight.push(p);
		send(p, now);
	}

	function send(p:LanPacket, now:Float)
	{
		p.at = sent = now;
		p.tries++;
		p.passed = 0;
		out(DATA, p.seq, expected, p.data);
	}

	/** A packet from the other end: what can be read now, in order **/
	public function got(type:Int, seq:Int, ack:Int, data:Bytes, now:Float):Array<Bytes>
	{
		var read:Array<Bytes> = [];
		if(type == GONE) dead = true;
		if(type != DATA && type != ACK) return read;
		heard = now;

		if(type == ACK) for (p in flight) if(p.seq == seq)
		{
			if(p.tries == 1) // sent again: no telling which one this answers
			{
				var t:Float = now - p.at;
				wobble = trip < 0 ? t / 2 : wobble * 0.75 + Math.abs(t - trip) * 0.25;
				trip = trip < 0 ? t : trip * 0.875 + t * 0.125;
			}
			flight.remove(p);
			for (older in flight) if(older.seq < seq && older.at <= p.at && ++older.passed == 2) send(older, now); // two sent later are there: it was lost
			break;
		}
		while(flight.length > 0 && flight[0].seq < ack) flight.shift();

		if(type == DATA)
		{
			if(seq >= expected && seq < expected + WINDOW) early.set(seq, data);
			while(early.exists(expected))
			{
				read.push(early.get(expected));
				early.remove(expected++);
			}
			sent = now;
			out(ACK, seq, expected, null);
		}
		return read;
	}

	public function tick(now:Float)
	{
		if(now - heard > DEAD) dead = true;
		if(dead) return;
		var again:Float = trip < 0 ? 0.5 : Math.max(0.1, trip + wobble * 4);
		for (p in flight) if(now - p.at > Math.min(1.5, again * p.tries)) send(p, now);
		if(now - sent > ALIVE)
		{
			sent = now;
			out(ACK, -1, expected, null);
		}
	}
}
