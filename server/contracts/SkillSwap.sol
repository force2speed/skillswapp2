// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC721/extensions/ERC721URIStorage.sol";
import "@openzeppelin/contracts/access/Ownable.sol";

contract SkillSwap is ERC721URIStorage, Ownable {
    uint256 private _nextTokenId;
    uint256 private _nextOfferId;
    uint256 private _nextMatchId;

    struct Offer {
        uint256 id;
        address provider;
        string skillOffered;
        string skillRequested;
        string description;
        uint256 duration;
        bool isActive;
    }

    struct Review {
        address reviewer;
        uint8 rating;
        string comment;
    }
    
    struct Match {
        uint256 id;
        uint256 offerId;
        address provider;
        address requester;
        string providerSkill;
        string requesterSkill;
        bool providerConfirmed;
        bool requesterConfirmed;
        bool isCompleted;
        uint256 timestamp;
    }

    mapping(uint256 => Offer) public offers;
    mapping(address => uint256) public reputation;
    mapping(address => Review[]) public reviews;
    mapping(uint256 => Match) public matches;
    mapping(address => uint256[]) private userMatches;

    event SkillPosted(uint256 offerId, address indexed provider, string skillOffered, string skillRequested);
    event OfferCompleted(uint256 offerId, address indexed provider, address indexed receiver);
    event ReviewSubmitted(address indexed reviewer, address indexed reviewee, uint8 rating, string comment);
    event BadgeMinted(address indexed user, uint256 tokenId, string tokenURI);
    event MatchRequested(uint256 indexed matchId, uint256 indexed offerId, address indexed requester);
    event MatchAccepted(uint256 indexed matchId, address indexed provider, address indexed requester);
    event MatchConfirmed(uint256 indexed matchId, address indexed confirmer);
    event MatchCompleted(uint256 indexed matchId);

    constructor() ERC721("SkillSwapBadge", "SSB") {}

    function postSkill(
        string memory _skillOffered,
        string memory _skillRequested,
        string memory _description,
        uint256 _duration
    ) external {
        require(bytes(_skillOffered).length > 0, "Skill offered required");
        require(bytes(_skillRequested).length > 0, "Skill requested required");

        uint256 offerId = _nextOfferId++;
        offers[offerId] = Offer({
            id: offerId,
            provider: msg.sender,
            skillOffered: _skillOffered,
            skillRequested: _skillRequested,
            description: _description,
            duration: _duration,
            isActive: true
        });

        emit SkillPosted(offerId, msg.sender, _skillOffered, _skillRequested);
    }

    function requestMatch(uint256 _offerId) external {
        require(_offerId < _nextOfferId, "Invalid offer ID");
        
        Offer storage offer = offers[_offerId];
        require(offer.isActive, "Offer is not active");
        require(offer.provider != msg.sender, "Cannot match your own offer");
        
        // Create a new match
        uint256 matchId = _nextMatchId++;
        matches[matchId] = Match({
            id: matchId,
            offerId: _offerId,
            provider: offer.provider,
            requester: msg.sender,
            providerSkill: offer.skillOffered,
            requesterSkill: offer.skillRequested,
            providerConfirmed: false,
            requesterConfirmed: false,
            isCompleted: false,
            timestamp: block.timestamp
        });

        // Add to both users' match lists
        userMatches[offer.provider].push(matchId);
        userMatches[msg.sender].push(matchId);
        
        // Deactivate the offer
        offer.isActive = false;
        
        emit MatchRequested(matchId, _offerId, msg.sender);
    }

    function confirmCompletion(uint256 _matchId) external {
        require(_matchId < _nextMatchId, "Invalid match ID");
        
        Match storage m = matches[_matchId];
        require(!m.isCompleted, "Match already completed");
        require(
            msg.sender == m.provider || msg.sender == m.requester,
            "Not part of this match"
        );

        // Mark confirmation
        if (msg.sender == m.provider) {
            m.providerConfirmed = true;
        } else {
            m.requesterConfirmed = true;
        }

        emit MatchConfirmed(_matchId, msg.sender);

        // If both confirmed, complete the match and award reputation
        if (m.providerConfirmed && m.requesterConfirmed) {
            m.isCompleted = true;
            reputation[m.provider] += 15;
            reputation[m.requester] += 15;
            
            emit MatchCompleted(_matchId);
        }
    }

    function getUserMatches(address _user) external view returns (Match[] memory) {
        uint256[] memory matchIds = userMatches[_user];
        Match[] memory userMatchList = new Match[](matchIds.length);
        
        for (uint256 i = 0; i < matchIds.length; i++) {
            userMatchList[i] = matches[matchIds[i]];
        }
        
        return userMatchList;
    }

    function getActiveOffers() external view returns (Offer[] memory) {
        uint256 count = 0;
        for (uint256 i = 0; i < _nextOfferId; i++) {
            if (offers[i].isActive) count++;
        }

        Offer[] memory activeOffers = new Offer[](count);
        uint256 index = 0;
        for (uint256 i = 0; i < _nextOfferId; i++) {
            if (offers[i].isActive) {
                activeOffers[index] = offers[i];
                index++;
            }
        }
        return activeOffers;
    }

    function getOffers() external view returns (Offer[] memory) {
        Offer[] memory allOffers = new Offer[](_nextOfferId);
        for (uint256 i = 0; i < _nextOfferId; i++) {
            allOffers[i] = offers[i];
        }
        return allOffers;
    }

    function completeOffer(uint256 _offerId) external {
        Offer storage offer = offers[_offerId];
        require(offer.isActive, "Offer not active");
        require(msg.sender != offer.provider, "Provider cannot complete own offer");

        offer.isActive = false;
        reputation[offer.provider] += 10;

        emit OfferCompleted(_offerId, offer.provider, msg.sender);
    }

    function leaveReview(address _reviewee, uint8 _rating, string calldata _comment) external {
        require(_rating >= 1 && _rating <= 5, "Invalid rating");

        reviews[_reviewee].push(Review({
            reviewer: msg.sender,
            rating: _rating,
            comment: _comment
        }));

        if (_rating >= 4) {
            reputation[_reviewee] += 5;
        } else if (_rating == 1 && reputation[_reviewee] > 0) {
            reputation[_reviewee] -= 2;
        }

        emit ReviewSubmitted(msg.sender, _reviewee, _rating, _comment);
    }

    function mintBadge(string memory tokenURI) external {
        require(reputation[msg.sender] >= 50, "Not enough reputation");

        uint256 tokenId = _nextTokenId++;
        _mint(msg.sender, tokenId);
        _setTokenURI(tokenId, tokenURI);

        emit BadgeMinted(msg.sender, tokenId, tokenURI);
    }

    function getReviews(address _user) external view returns (Review[] memory) {
        return reviews[_user];
    }
    
    function getUserReputation(address _user) external view returns (uint256) {
        return reputation[_user];
    }
}