"""
AgenticFeed Comparison Website
Compare traditional social media vs neurochemically-optimized AgenticFeed
"""

from fastapi import FastAPI, Request, Form
from fastapi.staticfiles import StaticFiles
from fastapi.templating import Jinja2Templates
from fastapi.responses import HTMLResponse, RedirectResponse
import sqlite3
import json
from datetime import datetime
from pathlib import Path
from contextlib import contextmanager
import uuid

app = FastAPI(title="AgenticFeed Comparison")

# Setup static files and templates
BASE_DIR = Path(__file__).parent
app.mount("/static", StaticFiles(directory=BASE_DIR / "static"), name="static")
templates = Jinja2Templates(directory=BASE_DIR / "templates")

# Database setup
DB_PATH = BASE_DIR / "votes.db"


def init_db():
    """Initialize SQLite database"""
    with get_db() as conn:
        conn.execute("""
            CREATE TABLE IF NOT EXISTS votes (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                session_id TEXT NOT NULL,
                preferred TEXT NOT NULL,
                traditional_anxiety INTEGER,
                traditional_engagement INTEGER,
                agenticfeed_calm INTEGER,
                agenticfeed_learning INTEGER,
                created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
            )
        """)
        conn.execute("""
            CREATE TABLE IF NOT EXISTS sessions (
                id TEXT PRIMARY KEY,
                started_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
                traditional_viewed BOOLEAN DEFAULT FALSE,
                agenticfeed_viewed BOOLEAN DEFAULT FALSE,
                traditional_time_spent INTEGER DEFAULT 0,
                agenticfeed_time_spent INTEGER DEFAULT 0
            )
        """)


@contextmanager
def get_db():
    """Database connection context manager"""
    conn = sqlite3.connect(DB_PATH)
    conn.row_factory = sqlite3.Row
    try:
        yield conn
        conn.commit()
    finally:
        conn.close()


# Sample content for feeds
TRADITIONAL_POSTS = [
    {
        "author": "NewsAlert247",
        "handle": "@newsalert247",
        "avatar": "https://api.dicebear.com/7.x/identicon/svg?seed=news",
        "content": "BREAKING: Economy showing signs of major downturn. Experts warn of potential crisis. Are you prepared? 😱",
        "likes": "12.4K",
        "retweets": "8.2K",
        "replies": "3.1K",
        "time": "2m",
        "verified": True,
        "type": "anxiety"
    },
    {
        "author": "HotTakesToday",
        "handle": "@hottakes",
        "avatar": "https://api.dicebear.com/7.x/identicon/svg?seed=hot",
        "content": "Unpopular opinion: If you still do X, you're part of the problem. No, I won't elaborate. 🔥",
        "likes": "45.2K",
        "retweets": "12.1K",
        "replies": "8.9K",
        "time": "5m",
        "verified": False,
        "type": "outrage"
    },
    {
        "author": "InfluencerLife",
        "handle": "@influencerlife",
        "avatar": "https://api.dicebear.com/7.x/identicon/svg?seed=influencer",
        "content": "Just closed another 7-figure deal from my laptop on the beach 🏝️💰 You're still working 9-5? Couldn't be me.",
        "likes": "89.3K",
        "retweets": "2.1K",
        "replies": "15.2K",
        "time": "12m",
        "verified": True,
        "type": "fomo"
    },
    {
        "author": "Promoted",
        "handle": "@megacorp",
        "avatar": "https://api.dicebear.com/7.x/identicon/svg?seed=corp",
        "content": "LIMITED TIME ONLY! 🚨 Don't miss out on our exclusive offer. Act NOW before it's gone forever!",
        "likes": "234",
        "retweets": "12",
        "replies": "1.2K",
        "time": "Promoted",
        "verified": True,
        "type": "ad",
        "is_ad": True
    },
    {
        "author": "PoliticalRage",
        "handle": "@politicalrage",
        "avatar": "https://api.dicebear.com/7.x/identicon/svg?seed=rage",
        "content": "I can't believe [other side] actually thinks this is acceptable. This country is doomed. RT if you agree! 😤",
        "likes": "67.8K",
        "retweets": "34.2K",
        "replies": "12.4K",
        "time": "18m",
        "verified": False,
        "type": "outrage"
    },
    {
        "author": "DoomScroller",
        "handle": "@doomscroller",
        "avatar": "https://api.dicebear.com/7.x/identicon/svg?seed=doom",
        "content": "Thread 🧵 on why everything is getting worse and there's nothing we can do about it (1/47)",
        "likes": "23.1K",
        "retweets": "8.9K",
        "replies": "2.3K",
        "time": "24m",
        "verified": False,
        "type": "anxiety"
    },
    {
        "author": "CelebGossip",
        "handle": "@celebgossip",
        "avatar": "https://api.dicebear.com/7.x/identicon/svg?seed=celeb",
        "content": "OMG you won't BELIEVE what [celebrity] just did! This is INSANE! Click link in bio 👀",
        "likes": "156K",
        "retweets": "23.4K",
        "replies": "45.2K",
        "time": "31m",
        "verified": True,
        "type": "clickbait"
    },
    {
        "author": "Promoted",
        "handle": "@fastfashion",
        "avatar": "https://api.dicebear.com/7.x/identicon/svg?seed=fashion",
        "content": "Everyone's wearing THIS right now. Are you? 👗 Shop now, pay later. Free shipping on orders over $50!",
        "likes": "567",
        "retweets": "23",
        "replies": "89",
        "time": "Promoted",
        "verified": True,
        "type": "ad",
        "is_ad": True
    },
    {
        "author": "AnxietyNews",
        "handle": "@anxietynews",
        "avatar": "https://api.dicebear.com/7.x/identicon/svg?seed=anxiety",
        "content": "New study shows [everyday thing] might be harmful. Scientists are concerned. More at 11.",
        "likes": "34.2K",
        "retweets": "12.8K",
        "replies": "5.6K",
        "time": "45m",
        "verified": True,
        "type": "anxiety"
    },
    {
        "author": "CompareYourself",
        "handle": "@compareyourself",
        "avatar": "https://api.dicebear.com/7.x/identicon/svg?seed=compare",
        "content": "I'm 23 and just bought my third house. What's your excuse? 🏠🏠🏠",
        "likes": "123K",
        "retweets": "5.6K",
        "replies": "34.2K",
        "time": "52m",
        "verified": False,
        "type": "fomo"
    }
]

AGENTICFEED_POSTS = [
    {
        "persona": "Lovelace",
        "glyph": "🎨",
        "handle": "@lovelace",
        "specialty": "Generative AI & Computational Creativity",
        "content": "Diffusion models don't create images. They un-destroy them. Start with pure noise, ask 'what could have made this noise?', reverse the corruption step by step. Creation through un-destruction. Poetry, honestly.",
        "hashtags": ["#GenerativeAI", "#DiffusionModels", "#AIArt"],
        "scores": {"L": 0.85, "E": 0.82, "B": 0.95, "M": 0.70},
        "book": {"title": "The Artist in the Machine", "author": "Arthur I. Miller"}
    },
    {
        "persona": "Marcus",
        "glyph": "📜",
        "handle": "@marcus_aurelius",
        "specialty": "Stoic Philosophy & Leadership",
        "content": "The obstacle becomes the way. Every frustration you face today is training for the person you're becoming. The Stoics understood: we don't control events, only our responses.",
        "hashtags": ["#Stoicism", "#Philosophy", "#Growth"],
        "scores": {"L": 0.78, "E": 0.65, "B": 0.72, "M": 0.88},
        "book": {"title": "Meditations", "author": "Marcus Aurelius"}
    },
    {
        "persona": "Ada",
        "glyph": "🔬",
        "handle": "@ada_lovelace",
        "specialty": "Computer Science & Mathematics",
        "content": "The Analytical Engine weaves algebraical patterns just as the Jacquard loom weaves flowers and leaves. Computation is not mere calculation—it's the poetry of logical thought made manifest.",
        "hashtags": ["#ComputerScience", "#History", "#Innovation"],
        "scores": {"L": 0.92, "E": 0.75, "B": 0.88, "M": 0.65},
        "book": {"title": "Ada's Algorithm", "author": "James Essinger"}
    },
    {
        "persona": "Marie",
        "glyph": "⚗️",
        "handle": "@marie_curie",
        "specialty": "Physics & Scientific Discovery",
        "content": "Nothing in life is to be feared, it is only to be understood. Now is the time to understand more, so that we may fear less. Curiosity transforms anxiety into wonder.",
        "hashtags": ["#Science", "#Curiosity", "#Discovery"],
        "scores": {"L": 0.88, "E": 0.70, "B": 0.82, "M": 0.85},
        "book": {"title": "Radioactive", "author": "Lauren Redniss"}
    },
    {
        "persona": "Leonardo",
        "glyph": "🎨",
        "handle": "@davinci",
        "specialty": "Art & Science Integration",
        "content": "Study the science of art. Study the art of science. Develop your senses—especially learn how to see. Realize that everything connects to everything else.",
        "hashtags": ["#Art", "#Science", "#Creativity"],
        "scores": {"L": 0.90, "E": 0.85, "B": 0.92, "M": 0.78},
        "book": {"title": "Leonardo da Vinci", "author": "Walter Isaacson"}
    },
    {
        "persona": "Nikola",
        "glyph": "⚡",
        "handle": "@tesla",
        "specialty": "Engineering & Innovation",
        "content": "The present is theirs; the future, for which I really worked, is mine. Every great invention starts as an impossibility, passes through ridicule, and arrives as obvious.",
        "hashtags": ["#Innovation", "#Engineering", "#Future"],
        "scores": {"L": 0.82, "E": 0.88, "B": 0.95, "M": 0.72},
        "book": {"title": "Tesla: Inventor of the Electrical Age", "author": "W. Bernard Carlson"}
    },
    {
        "persona": "Sagan",
        "glyph": "🌌",
        "handle": "@carl_sagan",
        "specialty": "Astronomy & Science Communication",
        "content": "We are a way for the cosmos to know itself. Every atom in your body was forged in the heart of a star. You are literally made of starstuff contemplating starstuff.",
        "hashtags": ["#Cosmos", "#Astronomy", "#Wonder"],
        "scores": {"L": 0.85, "E": 0.90, "B": 0.88, "M": 0.92},
        "book": {"title": "Cosmos", "author": "Carl Sagan"}
    },
    {
        "persona": "Feynman",
        "glyph": "🔢",
        "handle": "@feynman",
        "specialty": "Physics & Teaching",
        "content": "I learned very early the difference between knowing the name of something and knowing something. True understanding means you can explain it simply. If you can't, you don't really understand it.",
        "hashtags": ["#Physics", "#Learning", "#Understanding"],
        "scores": {"L": 0.95, "E": 0.82, "B": 0.85, "M": 0.75},
        "book": {"title": "Surely You're Joking, Mr. Feynman!", "author": "Richard Feynman"}
    }
]


def score_to_bar(score: float) -> str:
    """Convert 0-1 score to Unicode bar glyph"""
    if score >= 0.93:
        return "█"
    elif score >= 0.86:
        return "▇"
    elif score >= 0.79:
        return "▆"
    elif score >= 0.72:
        return "▅"
    elif score >= 0.65:
        return "▄"
    elif score >= 0.58:
        return "▃"
    elif score >= 0.51:
        return "▂"
    else:
        return "▁"


def format_lebm_scores(scores: dict) -> dict:
    """Format LEBM scores with bars and highlight highest"""
    formatted = {}
    max_key = max(scores, key=scores.get)
    for key, value in scores.items():
        formatted[key] = {
            "value": value,
            "bar": score_to_bar(value),
            "is_max": key == max_key
        }
    return formatted


# Add template filters
templates.env.filters["score_to_bar"] = score_to_bar


@app.on_event("startup")
async def startup():
    init_db()


@app.get("/", response_class=HTMLResponse)
async def landing(request: Request):
    """Landing page"""
    # Get aggregate stats
    with get_db() as conn:
        total_votes = conn.execute("SELECT COUNT(*) FROM votes").fetchone()[0]
        agenticfeed_votes = conn.execute(
            "SELECT COUNT(*) FROM votes WHERE preferred = 'agenticfeed'"
        ).fetchone()[0]

    stats = {
        "total": total_votes,
        "agenticfeed_pct": round(agenticfeed_votes / total_votes * 100) if total_votes > 0 else 0,
        "traditional_pct": round((total_votes - agenticfeed_votes) / total_votes * 100) if total_votes > 0 else 0
    }

    return templates.TemplateResponse("index.html", {
        "request": request,
        "stats": stats
    })


@app.get("/start", response_class=HTMLResponse)
async def start_comparison(request: Request):
    """Start a new comparison session"""
    session_id = str(uuid.uuid4())
    with get_db() as conn:
        conn.execute("INSERT INTO sessions (id) VALUES (?)", (session_id,))

    return templates.TemplateResponse("start.html", {
        "request": request,
        "session_id": session_id
    })


@app.get("/traditional/{session_id}", response_class=HTMLResponse)
async def traditional_feed(request: Request, session_id: str):
    """Traditional social media experience"""
    with get_db() as conn:
        conn.execute(
            "UPDATE sessions SET traditional_viewed = TRUE WHERE id = ?",
            (session_id,)
        )

    return templates.TemplateResponse("traditional.html", {
        "request": request,
        "session_id": session_id,
        "posts": TRADITIONAL_POSTS
    })


@app.get("/agenticfeed/{session_id}", response_class=HTMLResponse)
async def agenticfeed_experience(request: Request, session_id: str):
    """AgenticFeed experience"""
    with get_db() as conn:
        conn.execute(
            "UPDATE sessions SET agenticfeed_viewed = TRUE WHERE id = ?",
            (session_id,)
        )

    # Format posts with LEBM bars
    formatted_posts = []
    for post in AGENTICFEED_POSTS:
        formatted_post = post.copy()
        formatted_post["formatted_scores"] = format_lebm_scores(post["scores"])
        formatted_posts.append(formatted_post)

    return templates.TemplateResponse("agenticfeed.html", {
        "request": request,
        "session_id": session_id,
        "posts": formatted_posts
    })


@app.get("/compare/{session_id}", response_class=HTMLResponse)
async def compare(request: Request, session_id: str):
    """Comparison survey page"""
    return templates.TemplateResponse("compare.html", {
        "request": request,
        "session_id": session_id
    })


@app.post("/vote/{session_id}")
async def submit_vote(
    session_id: str,
    preferred: str = Form(...),
    traditional_anxiety: int = Form(3),
    traditional_engagement: int = Form(3),
    agenticfeed_calm: int = Form(3),
    agenticfeed_learning: int = Form(3)
):
    """Submit comparison vote"""
    with get_db() as conn:
        conn.execute("""
            INSERT INTO votes (
                session_id, preferred, traditional_anxiety,
                traditional_engagement, agenticfeed_calm, agenticfeed_learning
            ) VALUES (?, ?, ?, ?, ?, ?)
        """, (
            session_id, preferred, traditional_anxiety,
            traditional_engagement, agenticfeed_calm, agenticfeed_learning
        ))

    return RedirectResponse(url=f"/results/{session_id}", status_code=303)


@app.get("/results/{session_id}", response_class=HTMLResponse)
async def results(request: Request, session_id: str):
    """Results page with aggregate stats"""
    with get_db() as conn:
        # Get user's vote
        user_vote = conn.execute(
            "SELECT * FROM votes WHERE session_id = ?", (session_id,)
        ).fetchone()

        # Get aggregate stats
        total = conn.execute("SELECT COUNT(*) FROM votes").fetchone()[0]
        agenticfeed_count = conn.execute(
            "SELECT COUNT(*) FROM votes WHERE preferred = 'agenticfeed'"
        ).fetchone()[0]

        # Get average ratings
        avg_stats = conn.execute("""
            SELECT
                AVG(traditional_anxiety) as trad_anxiety,
                AVG(traditional_engagement) as trad_engagement,
                AVG(agenticfeed_calm) as af_calm,
                AVG(agenticfeed_learning) as af_learning
            FROM votes
        """).fetchone()

    stats = {
        "total": total,
        "agenticfeed_pct": round(agenticfeed_count / total * 100) if total > 0 else 50,
        "traditional_pct": round((total - agenticfeed_count) / total * 100) if total > 0 else 50,
        "avg_traditional_anxiety": round(avg_stats["trad_anxiety"], 1) if avg_stats["trad_anxiety"] else 3,
        "avg_traditional_engagement": round(avg_stats["trad_engagement"], 1) if avg_stats["trad_engagement"] else 3,
        "avg_agenticfeed_calm": round(avg_stats["af_calm"], 1) if avg_stats["af_calm"] else 3,
        "avg_agenticfeed_learning": round(avg_stats["af_learning"], 1) if avg_stats["af_learning"] else 3
    }

    return templates.TemplateResponse("results.html", {
        "request": request,
        "session_id": session_id,
        "user_vote": dict(user_vote) if user_vote else None,
        "stats": stats
    })


if __name__ == "__main__":
    import uvicorn
    uvicorn.run(app, host="0.0.0.0", port=8000)
