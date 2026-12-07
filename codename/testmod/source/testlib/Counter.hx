package testlib;

class Counter {
	public static var made:Int = 0;
	public var count:Int = 0;

	public function new() Counter.made++;
	public function add(n:Int) {
		count += n;
		return count;
	}
}
