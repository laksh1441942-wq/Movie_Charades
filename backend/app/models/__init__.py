"""SQLAlchemy models.

Importing this package registers every table on Base.metadata, which is what
`Base.metadata.create_all()` and the seed scripts rely on.
"""

from app.models.dialogue import Dialogue
from app.models.game import Game, GameAnswer
from app.models.movie import Movie
from app.models.movie_video import MovieVideo
from app.models.question import Question

__all__ = ["Dialogue", "Game", "GameAnswer", "Movie", "MovieVideo", "Question"]