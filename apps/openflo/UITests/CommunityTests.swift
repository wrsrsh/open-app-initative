import XCTest

extension OpenFloUITests {
    func community(slow:Bool=false){
        launch(mid:true,extra:slow ? ["-slow-materials"]:[])
        tap("tab-Secret Chats")
        need("community-search")
    }

    func testCommunityWalk(){
        launch(mid:true)
        shot(133,"before-community","today-title")
        tap("tab-Secret Chats");need("community-search")
        shot(175,"community","discussion-archive")
        app.swipeUp(velocity:.slow);shot(176,"discussion-preview")
        visible("discussion-cycle");shot(177,"interests-strip")
        visible("like-cycle");shot(178,"illustrated")
        visible("vote-poll-2");shot(179,"poll")
        tap("tab-Secret Chats")
        shot(180,"compose-option","new-post")
    }

    func testComposeAndReview(){
        community()
        shot(180,"before-draft","new-post")
        tap("new-post");shot(181,"new-post","draft-text")
        XCTAssertFalse(need("draft-post").isEnabled)
        enter("draft-text","On day one I want to stay home and read.")
        shot(182,"post-text");tap("draft-poll")
        shot(187,"poll-blank","poll-question")
        enter("poll-question","What does your first day look like?\n")
        need("poll-option-0").typeText("A quiet day\n")
        XCTAssertFalse(need("draft-post").isEnabled)
        need("poll-option-1").typeText("Out and about\n")
        XCTAssertTrue(need("draft-post").isEnabled)
        visible("poll-add");shot(183,"poll-draft")
        tap("draft-post");shot(184,"topic-chooser","draft-topic-Cycle and periods")
        XCTAssertFalse(need("publish-local-post").isEnabled)
        tap("draft-topic-Cycle and periods");shot(185,"chosen-topic")
        tap("publish-local-post");shot(186,"my-post","Delete local post")
        tap("Delete local post");tap("Delete");need("community-search")
    }

    func testPollAndReplies(){
        community(slow:true)
        visible("vote-poll-3")
        // The sample subscribes to Periods. Exercise both directions before voting.
        XCTAssertTrue(visible("follow-poll").isSelected)
        tap("follow-poll")
        XCTAssertEqual(need("follow-poll").label,"Follow")
        XCTAssertFalse(need("follow-poll").isSelected)
        shot(179,"before-follow")
        tap("follow-poll")
        XCTAssertTrue(need("follow-poll").isSelected)
        XCTAssertEqual(need("follow-poll").label,"Following")
        visible("vote-poll-1");shot(188,"voting");tap("vote-poll-1")
        XCTAssertTrue(need("vote-poll-1").isSelected)
        shot(189,"poll-result")
        tap("replies-poll");shot(190,"opening-thread","discussion-loading")
        tap("reply-text");shot(191,"new-reply")
        need("reply-text").typeText("Keeping a record each month helps me notice what changed. I also use the calendar to save questions for my next visit.")
        shot(192,"reply-writing");tap("reply-send")
        shot(193,"posted","reply-sort-My")
        tap("reply-sort-Top");visible("reply-menu-1");shot(194,"full-discussion")
        tap("reply-to-0");enter("reply-text","Thanks for sharing.");tap("reply-send")
        tap("reply-sort-Top");visible("reply-menu-2")
        proof("nested-reply")
    }

    func testInterests(){
        community()
        shot(175,"before-interests","more-archive")
        tap("more-archive");shot(195,"options","Manage your interests")
        tap("Manage your interests");shot(196,"interests","interest-All")
        visible("subscribe-Health");shot(197,"interest-health")
        visible("block-PCOS");shot(198,"interest-bottom")
        tap("block-PCOS");shot(199,"block-prompt","Block")
        tap("Block");shot(200,"blocked")
        tap("interest-Period & Cycle");shot(201,"period-interests")
        tap("interest-My");shot(202,"my-interests")
        back()
        tap("more-cycle");shot(203,"hide-prompt","Hide this topic")
        tap("Hide this topic");shot(204,"topic-hidden","undo-hide")
        XCTAssertTrue(need("undo-hide").isHittable)
        XCTAssertFalse(find("discussion-cycle").exists)
        tap("undo-hide");need("discussion-cycle")
        XCTAssertTrue(find("undo-hide").waitForNonExistence(timeout: 3))
    }

    func testReadOnlyAndReport(){
        community()
        shot(175,"before-archive","discussion-archive")
        tap("discussion-archive");shot(205,"archive","reply-sort-Top")
        XCTAssertFalse(find("reply-send").exists)
        visible("reply-menu-0");shot(206,"archive-comments")
        tap("reply-menu-0");shot(207,"report-menu","Report comment")
        tap("Report comment");shot(208,"confirmation","report-receipt")
        tap("report-receipt")
    }

    func testSearchConversation(){
        community()
        shot(175,"before-search","community-search")
        tap("community-search");shot(209,"community-search","chat-query")
        enter("chat-query","pre mens");shot(210,"auto-complete","search-hint")
        tap("search-hint");shot(211,"results","search-post-skin")
        app.swipeUp(velocity:.slow);shot(212,"topic-results")
        app.swipeUp(velocity:.slow);shot(213,"reply-results")
        tap("results-Replies");shot(214,"all-replies")
        tap("results-All");tap("search-post-skin")
        shot(215,"post","save-skin");tap("save-skin");shot(216,"bookmarked")
        XCTAssertEqual(need("save-skin").label,"Remove bookmark")
        tap("like-skin");tap("reply-like-0");shot(217,"liked")
    }
}
