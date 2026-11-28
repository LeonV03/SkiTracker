import functools
import threading
import urllib.request
from http.server import ThreadingHTTPServer

import pytest

from serve import RangeHandler


@pytest.fixture
def server(tmp_path):
    (tmp_path / "data.pmtiles").write_bytes(bytes(range(100)))
    handler = functools.partial(RangeHandler, directory=str(tmp_path))
    httpd = ThreadingHTTPServer(("127.0.0.1", 0), handler)
    t = threading.Thread(target=httpd.serve_forever, daemon=True)
    t.start()
    yield f"http://127.0.0.1:{httpd.server_address[1]}"
    httpd.shutdown()


def get(url, range_header=None):
    req = urllib.request.Request(url, headers={"Range": range_header} if range_header else {})
    try:
        with urllib.request.urlopen(req) as r:
            return r.status, dict(r.headers), r.read()
    except urllib.error.HTTPError as e:
        return e.code, dict(e.headers), b""


def test_full_file_with_cors(server):
    status, headers, body = get(server + "/data.pmtiles")
    assert status == 200 and len(body) == 100
    assert headers["Access-Control-Allow-Origin"] == "*"
    assert headers["Accept-Ranges"] == "bytes"


def test_byte_range(server):
    status, headers, body = get(server + "/data.pmtiles", "bytes=10-19")
    assert status == 206
    assert body == bytes(range(10, 20))
    assert headers["Content-Range"] == "bytes 10-19/100"


def test_open_and_suffix_ranges(server):
    assert get(server + "/data.pmtiles", "bytes=95-")[2] == bytes(range(95, 100))
    assert get(server + "/data.pmtiles", "bytes=-3")[2] == bytes([97, 98, 99])


def test_testdata_is_served_without_path_escape(server, tmp_path, monkeypatch):
    import serve
    td = tmp_path / "td"
    td.mkdir()
    (td / "dag.gpx").write_text("<gpx/>")
    monkeypatch.setattr(serve, "TESTDATA_DIR", td)
    assert get(server + "/testdata/dag.gpx")[2] == b"<gpx/>"
    # "../" tricks only ever resolve to a file name inside testdata/.
    assert get(server + "/testdata/..%2F..%2Fdata.pmtiles")[0] == 404


def test_range_past_end_is_416(server):
    assert get(server + "/data.pmtiles", "bytes=200-300")[0] == 416
