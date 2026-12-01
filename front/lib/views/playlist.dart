import 'package:flutter/material.dart';
import 'package:front/components.dart';
import 'package:front/manager.dart';

class PlaylistsView extends StatefulWidget {
  const PlaylistsView({super.key});

  @override
  State<PlaylistsView> createState() => _PlaylistsViewState();
}

class _PlaylistsViewState extends State<PlaylistsView> {
  List _playlists = [];
  bool _isLoading = true;

  @override
  void initState() {
    _load();
    super.initState();
  }

  Future<void> _load() async {
    List data = await get<ApiManager>().getPlaylists();
    if (!mounted) return;
    setState(() {
      _playlists = data;
      _isLoading = false;
    });
  }

  Future<void> _createPlaylistDialog() async {
    String input = '';

    final String? name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("New Playlist"),
        content: TextField(
          autofocus: true,
          decoration: const InputDecoration(hintText: "Playlist name"),
          onChanged: (val) => input = val,
          onSubmitted: (val) => Navigator.pop(ctx, val.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, input.trim()),
            child: const Text("Create"),
          ),
        ],
      ),
    );

    if (name == null || name.isEmpty) return;

    final created = await get<ApiManager>().createPlaylist(name);
    if (created == null || !mounted) return;

    setState(() => _playlists.add(created));

    final updated = await Navigator.push<bool>(
      context,
      MaterialPageRoute<bool>(
        builder: (context) => PlaylistEditView(playlist: created, isNew: true),
      ),
    );
    if (updated == true && mounted) {
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16.0),
          child: ElevatedButton.icon(
            onPressed: () {
              _createPlaylistDialog();  
            },
            icon: const Icon(Icons.add),
            label: const Text("Create Playlist"),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.purpleAccent,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(50),
            ),
          ),
        ),
        Expanded( 
          child: _isLoading 
            ? Center(child: CircularProgressIndicator(color: Colors.purple)) 
            : RefreshIndicator(
                color: Colors.purple,
                onRefresh: () async { _load(); },
                child: ListView.builder(
                  itemCount: _playlists.length,
                  itemBuilder: (context, index) {
                    var playlist = _playlists[index];
                    return GenCard(
                      title: playlist["name"],
                      subtitle: "ID: ${playlist["id"] ?? '?'} - ${playlist["comment"] ?? 'no comment'}",
                      icon: Icons.queue_music,
                      onClick: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (context) => PlaylistView(playlist: playlist),
                          ),
                        );
                      },
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          GenButton(
                            hoverColor:Color(0xFFFFFFFF),
                            defColor: Color(0x80BBBBBB),
                            icon: Icons.edit_outlined,
                            onClick: () async {
                              final updated = await Navigator.push<bool>(
                                context,
                                MaterialPageRoute<bool>(
                                  builder: (context) => PlaylistEditView(playlist: playlist),
                                ),
                              );
                              if (updated == true && mounted) {
                                await _load();
                              }
                            },
                          ),
                          GenButton(
                            hoverColor: Color(0xFFFF0000),
                            defColor: Color(0x80FF0000),
                            icon: Icons.delete_outline,
                            onClick: () { get<ApiManager>().deletePlaylist(playlist["id"]); _load(); },
                          ),
                        ]
                      ),
                    );
                  },
                ),
              ),
            ),
      ],
    );
  }
}

class PlaylistView extends StatefulWidget {
  final Map<String, dynamic> playlist;
  const PlaylistView({super.key, required this.playlist});

  @override
  State<PlaylistView> createState() => _PlaylistViewState();

}

class _PlaylistViewState extends State<PlaylistView> {
  List<Song> _songs = [];
  bool _isLoading = true;

  @override
  void initState() {
    _load();
    super.initState();
  }

  Future<void> _load() async {
    List data = await get<ApiManager>().getPlaylist(widget.playlist["id"]);
    if (!mounted) return;
    setState(() {
      _songs = data.map((s) => Song.fromMap(s, defaultArtist: widget.playlist['name'] ?? 'Artist')).toList();
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.playlist["name"] ?? "Playlist")),
      body: Center(
        child: _isLoading 
          ? CircularProgressIndicator(color: Colors.purple) 
          : Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(height: 10),
            Expanded(
              child: RefreshIndicator(
                color: Colors.purple,
                onRefresh: () async { _load(); },
                child: ListView.builder(
                  itemCount: _songs.length,
                  itemBuilder: (context, index) {
                    var song = _songs[index];
                    return GenCard(
                      title: song.title, 
                      subtitle: "ID ${song.id}",
                      icon: Icons.music_note, 
                      onClick: () {
                        get<AudioManager>().groupPlay(_songs, index);
                      },
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}


class PlaylistEditView extends StatefulWidget {
  final Map<String, dynamic> playlist;
  final bool isNew;
  const PlaylistEditView({super.key, this.isNew = false, required this.playlist});

  @override
  State<PlaylistEditView> createState() => _PlaylistEditViewState();
}

class _PlaylistEditViewState extends State<PlaylistEditView> {
  final TextEditingController _searchController = TextEditingController();
  Map _results = {};
  List _existingSongs = [];
  List<String> _initialSongIds = [];
  List<String> songIds = [];
  bool _isLoading = false;
  bool _hasSearched = false;

  @override
  void initState() {
    super.initState();
    if (!widget.isNew) {
      _loadExistingSongs();
    }
  }

  Future<void> _loadExistingSongs() async {
    final data = await get<ApiManager>().getPlaylist(widget.playlist["id"]);
    if (!mounted) return;
    final existingIds = data.map((s) => s["id"].toString()).toList();
    setState(() {
      _existingSongs = data;
      _initialSongIds = existingIds;
      songIds = List.from(existingIds);
    });
  }
  
  Future<void> _search(String query) async {
    if (query.trim().isEmpty) return;

    setState(() {
      _isLoading = true;
      _hasSearched = true;
    });
    
    Map data = await get<ApiManager>().search(query);

    setState(() {
      _results = data;
      _isLoading = false;
    });
  }

  Future<void> _finishEditing() async {
    String? comment;

    if (widget.isNew) {
      String commentInput = '';
      final result = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text("Add Comment"),
          content: TextField(
            autofocus: true,
            decoration: const InputDecoration(hintText: "Comment (optional)"),
            onChanged: (val) => commentInput = val,
            onSubmitted: (val) => Navigator.pop(ctx, val.trim()),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, ''), 
              child: const Text("Skip"),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, commentInput.trim()),
              child: const Text("Save"),
            ),
          ],
        ),
      );

      if (result == null) return;
      comment = result.isNotEmpty ? result : null;
    }

    final toAdd = songIds.where((id) => !_initialSongIds.contains(id)).toList();
    final toRemove = <int>[];
    for (int i = 0; i < _initialSongIds.length; i++) {
      if (!songIds.contains(_initialSongIds[i])) {
        toRemove.add(i);
      }
    }

    await get<ApiManager>().updatePlaylist(
      widget.playlist["id"], comment: comment, songIdsToAdd: toAdd.isNotEmpty ? toAdd : null,
      songIndicesToRemove: toRemove.isNotEmpty ? toRemove : null,
    );

    if (mounted) {
      Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final List songs = (_results["songs"] as List?) ?? [];
    final bool isEmpty = songs.isEmpty;

    return Scaffold(
      appBar: AppBar(title: Text("Editing: ${widget.playlist["name"]}"), actions: [
        GenButton(hoverColor:Color(0xFF22FF60),defColor: Color(0x8022FF60), icon: Icons.check_outlined, onClick: () => _finishEditing())
      ]),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: TextField(
              controller: _searchController,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Search...',
                hintStyle: const TextStyle(color: Colors.white54),
                prefixIcon: const Icon(Icons.search, color: Colors.purpleAccent),
                filled: true,
                fillColor: Colors.black26,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(30),
                  borderSide: BorderSide.none,
                ),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.clear),
                  onPressed: () {
                    _searchController.clear();
                    setState(() {
                      _results = {};
                      _hasSearched = false;
                    });
                  },
                )
              ),
              onSubmitted: _search,
            ),
          ),
          
          Expanded(
             child: _isLoading
                ? const Center(child: CircularProgressIndicator(color: Colors.purple))
                : _hasSearched
                    ? (isEmpty
                        ? const Center(child: Text("No Results", style: TextStyle(color: Colors.grey)))
                        : _buildResultsList(songs))
                    : _buildResultsList(_existingSongs),
          ),   
        ],
      ),
    );
  }

  Widget _buildResultsList(List songs) {
    List<Widget> items = [];

    items.addAll(songs.asMap().entries.map((entry) {
      int idx = entry.key;
      var s = entry.value;
      return GenCard(
        title: s["title"] ?? "Song",
        subtitle: s["artist"] ?? "Artist",
        icon: Icons.music_note,
        onClick: () {
          List<Song> songList = songs.map((map) => Song.fromMap(map)).toList();
          get<AudioManager>().groupPlay(songList, idx);
        },
        trailing: songIds.contains(s["id"]) ? GenButton(
              hoverColor: Color(0xFFFF0000),
              defColor: Color(0x80FF0000),
              icon: Icons.delete_outline,
              onClick: () => setState(() => songIds.remove(s["id"])),
            )
            : GenButton(
              hoverColor:Color(0xFF22FF60),
              defColor: Color(0x8022FF60),
              icon: Icons.add_outlined,
              onClick: () => setState(() => songIds.add(s["id"])),
            ),
      );
    }));
  

    if (items.isEmpty) {
      return Center(child: Text("No Results", style: const TextStyle(color: Colors.grey)));
    }

    return ListView(children: items);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }
}

