"""SQLAlchemy models.

Importing this package registers every table on Base.metadata, which is what
`Base.metadata.create_all()` and the seed scripts rely on.
"""

from app.models.dialogue import Dialogue
from app.models.game import Game, GameAnswer
from app.models.movie import Movie
from app.models.movie_frame import FrameGameAnswer, MovieFrame
from app.models.movie_video import MovieVideo
from app.models.multiplayer import MultiplayerRoom, RoomGuess, RoomPlayer, RoomRound
from app.models.question import Question

__all__ = [
    "Dialogue",
    "FrameGameAnswer",
    "Game",
    "GameAnswer",
    "Movie",
    "MovieFrame",
    "MovieVideo",
    "MultiplayerRoom",
    "Question",
    "RoomGuess",
    "RoomPlayer",
    "RoomRound",
]