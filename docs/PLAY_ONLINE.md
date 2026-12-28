# Play online with friends

MegaMix finds lobbies on your own network by itself. To play with someone somewhere else, the **host** uses
[playit.gg](https://playit.gg), a free program that gives your lobby an address on the internet. You don't have to change
anything on your router. **Friends who join don't need playit**, only MegaMix.

## The host, the first time

### 1. Install playit

- **Windows:** download the installer from [playit.gg/download](https://playit.gg/download), run it and open Playit.gg.
- **Mac:** open [playit's releases](https://github.com/playit-cloud/playit-agent/releases/latest) and download the `.pkg` with the
  highest number. macOS blocks it the first time, because playit doesn't sign it. If you're fine with that, open it once, then go to
  **System Settings > Privacy & Security** and choose **Open Anyway**. Only do this with the file from playit's own page.

### 2. Connect it to your account

playit shows a link. Open it and sign in, or make a free account.

### 3. Make the tunnel

Open [New Tunnel](https://playit.gg/account/setup/new-tunnel) and choose:

| Setting | Value |
| --- | --- |
| Type | **Custom UDP** (or **Other software**, then **UDP**) |
| Port | **7766** |
| Computer | the one you play MegaMix on |

Then check these under the tunnel's **Origin Configuration**:

```text
Local IP: 127.0.0.1
Local Port: 7766
Proxy Protocol: None
```

Custom TCP also works with MegaMix, but playit only offers it with Premium. You don't need it.

## The host, every time

1. Check that playit is running.
2. In MegaMix, choose **Multiplayer > Create Lobby**.
3. Copy the tunnel's address from playit (it looks like `name.ply.gg:12345`) and send it to your friends.

Anyone with the address can join while your lobby is open, so only give it to people you want to play with.

## Chat

Press **Y** to type to everyone in the lobby, also during a song, **Enter** to send and **Escape** to cancel. The key can be changed in
**Options > Controls**. Everyone needs hf18 or newer to see it.

## Friends who join

1. Choose **Multiplayer > Join Lobby > Join by address...**
2. Paste the address, with the `:` and the number after it, and press ENTER.

## If it doesn't work

- **Nobody can join:** the lobby has to be open and playit has to be running, on the same computer.
- **Still nothing:** check that the tunnel is **UDP**, that both ports are **7766** and that Proxy Protocol is **None**.
- **playit runs in Docker on a Mac or Windows PC:** `127.0.0.1` is Docker's own virtual machine there, not your computer. Set **Local IP** to
  `192.168.65.254` (Docker Desktop's address for your computer), or use playit's own installer from step 1 instead.
- **"That isn't an address":** copy it again from playit, without spaces.
- **A song is missing from the list:** you can only play songs that both of you have.
- **`PING` under the scores** is how long a message takes to the other game and back. Their notes run later by about half of it,
  so hits and misses look right; above about 500 ms their side plays by itself and only misses are shown.
- **It stutters or pauses:** the internet path is slow. Try another playit region, or let someone else host.
