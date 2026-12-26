import backend.LanUdp;
import haxe.io.Bytes;

/** Tests of lobbies over UDP (source/backend/LanUdp.hx), without the game. run.sh runs the first part, on a made-up bad network; built with hxcpp it also uses real sockets **/
class LanUdpTest
{
	static var failed:Int = 0;

	static function check(ok:Bool, what:String)
	{
		Sys.println((ok ? 'ok: ' : 'FAIL: ') + what);
		if(!ok) failed++;
	}

	// two streams, `lines` messages each way, one every `every` seconds: how late the latest came, or -1 if they didn't all come right
	static function play(loss:Float, delay:Float, jitter:Float, lines:Int, every:Float):Float
	{
		var now:Float = 0, air:Array<{at:Float, to:Int, type:Int, seq:Int, ack:Int, data:Bytes}> = [];
		var ends:Array<LanStream> = [];
		for (i in 0...2) ends.push(new LanStream(0, function(type, seq, ack, data) {
			for (_ in 0...(Math.random() < 0.02 ? 2 : 1)) // some come twice
				if(Math.random() >= loss) air.push({at: now + delay + Math.random() * jitter, to: 1 - i, type: type, seq: seq, ack: ack, data: data == null ? Bytes.alloc(0) : data});
		}));
		var pushed:Array<Int> = [0, 0], read:Array<Int> = [0, 0], late:Float = 0, times:Array<Array<Float>> = [[], []];
		while(now < lines * every + 30 && (read[0] < lines || read[1] < lines || !ends[0].empty() || !ends[1].empty()))
		{
			now += 0.005;
			for (i in 0...2) while(pushed[i] < lines && pushed[i] * every <= now && !ends[i].full())
			{
				times[i].push(now);
				ends[i].push(Bytes.ofString('$i ${pushed[i]++}'), now);
			}
			for (a in air.copy()) if(a.at <= now)
			{
				air.remove(a);
				for (data in ends[a.to].got(a.type, a.seq, a.ack, a.data, now))
				{
					if(data.toString() != '${1 - a.to} ${read[a.to]}') return -1;
					late = Math.max(late, now - times[1 - a.to][read[a.to]++]);
				}
			}
			for (e in ends) e.tick(now);
			if(ends[0].dead || ends[1].dead) return -1;
		}
		return read[0] == lines && read[1] == lines && ends[0].empty() && ends[1].empty() ? late : -1;
	}

	static function main()
	{
		var late:Float = play(0, 0.05, 0, 400, 0.05);
		check(late >= 0 && late < 0.07, 'a good network: all in order, latest $late s');
		late = play(0.05, 0.04, 0.03, 1000, 0.05);
		check(late >= 0 && late < 1.5, '5% lost, uneven: all in order, latest $late s');
		late = play(0.3, 0.04, 0.05, 400, 0.05);
		check(late >= 0, '30% lost: all in order, latest $late s');
		late = play(0.05, 0.05, 0.02, 1000, 0);
		check(late >= 0, 'a lot at once, 5% lost: all in order, in $late s');

		var s = new LanStream(0, (type, seq, ack, data) -> {});
		s.push(Bytes.ofString('x'), 0);
		s.tick(14);
		check(!s.dead, 'quiet for 14 s: still there');
		s.tick(16);
		check(s.dead, 'quiet for 16 s: gone');
		s = new LanStream(0, (type, seq, ack, data) -> {});
		check(s.got(LanStream.DATA, 5000, 0, Bytes.alloc(1), 0).length == 0 && s.got(LanStream.DATA, -7, 0, Bytes.alloc(1), 0).length == 0, 'numbers out of range are dropped');
		check(s.got(LanStream.DATA, 0, 0, Bytes.ofString('a'), 0).length == 1 && s.got(LanStream.DATA, 0, 0, Bytes.ofString('a'), 0).length == 0, 'one that comes twice is read once');

		#if cpp sockets(); #end
		if(failed > 0) Sys.exit(1);
	}

	#if cpp
	static var open:Bool = true;

	static function sockets()
	{
		var port:Int = 17866, relay:Int = 17867;
		var lobby = new sys.net.Socket();
		lobby.bind(new sys.net.Host('127.0.0.1'), port);
		lobby.listen(4);
		LanUdp.serve(port, () -> open);
		sys.thread.Thread.create(() -> while(true) // says each line back
		{
			var c = lobby.accept();
			sys.thread.Thread.create(() -> {
				try while(true) c.output.writeString(c.input.readLine() + '\n') catch(e:Dynamic) {}
				c.close();
			});
		});
		sys.thread.Thread.create(() -> { // the tunnel: loses one packet in ten
			var u = new sys.net.UdpSocket(), buf = Bytes.alloc(2048), guest:sys.net.Address = null, host = new sys.net.Address();
			u.bind(new sys.net.Host('127.0.0.1'), relay);
			host.host = new sys.net.Host('127.0.0.1').ip;
			host.port = port;
			while(true) try
			{
				var from = new sys.net.Address(), n:Int = u.readFrom(buf, 0, 2048, from);
				if(from.port != port) guest = from;
				if(Math.random() >= 0.1) u.sendTo(buf, 0, n, from.port == port ? guest : host);
			}
			catch(e:Dynamic) {}
		});
		Sys.sleep(0.2);

		for (at in [port, relay])
		{
			var s = LanUdp.connect('127.0.0.1', at);
			check(s != null, 'sockets, port $at: joined');
			if(s == null) continue;
			s.setTimeout(20);
			var t:Float = haxe.Timer.stamp(), good:Bool = true, long:String = StringTools.lpad('', 'x', 60000);
			for (i in 0...200)
			{
				s.output.writeString('line $i\n');
				if(s.input.readLine() != 'line $i') good = false;
			}
			check(good, 'sockets, port $at: 200 lines there and back, ${Math.round((haxe.Timer.stamp() - t) * 1000 / 200)} ms each');
			t = haxe.Timer.stamp();
			s.output.writeString(long + '\n');
			check(s.input.readLine() == long, 'sockets, port $at: a song list of 60 KB, ${Math.round((haxe.Timer.stamp() - t) * 1000)} ms');
			s.close();
		}
		open = false;
		var t:Float = haxe.Timer.stamp();
		check(LanUdp.connect('127.0.0.1', port) == null && LanUdp.connect('127.0.0.1', 17899) == null, 'sockets: no lobby, or nothing there: null after ${Math.round((haxe.Timer.stamp() - t) * 500)} ms');
		open = true;
		check(LanUdp.connect('127.0.0.1', port) != null, 'sockets: the next lobby can be joined');
	}
	#end
}
